import 'dart:convert';
import 'dart:math' as math;
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../data/sanaa_places.dart';
import '../models/driver_models.dart';
import '../utils/text_link_utils.dart';

enum LocationAccuracyLevel {
  exact,       // Google Maps link / direct lat,lng coordinates
  approximate, // Matched from local Sanaa dictionary
  nominatim,   // Resolved online via OpenStreetMap Nominatim
  unknown,     // Could not determine location
}

class ResolvedOrderStop {
  final DriverOrder order;
  final double? lat;
  final double? lng;
  final LocationAccuracyLevel accuracy;
  final String? matchedLabel;
  final String? mapUrl;
  final double? distanceFromDriverKm;
  final double? distanceFromPrevKm;

  const ResolvedOrderStop({
    required this.order,
    this.lat,
    this.lng,
    required this.accuracy,
    this.matchedLabel,
    this.mapUrl,
    this.distanceFromDriverKm,
    this.distanceFromPrevKm,
  });

  bool get hasLocation => lat != null && lng != null;

  ResolvedOrderStop copyWith({
    double? lat,
    double? lng,
    LocationAccuracyLevel? accuracy,
    String? matchedLabel,
    String? mapUrl,
    double? distanceFromDriverKm,
    double? distanceFromPrevKm,
  }) {
    return ResolvedOrderStop(
      order: order,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      accuracy: accuracy ?? this.accuracy,
      matchedLabel: matchedLabel ?? this.matchedLabel,
      mapUrl: mapUrl ?? this.mapUrl,
      distanceFromDriverKm: distanceFromDriverKm ?? this.distanceFromDriverKm,
      distanceFromPrevKm: distanceFromPrevKm ?? this.distanceFromPrevKm,
    );
  }
}

class DriverGpsResult {
  final double lat;
  final double lng;
  final bool isRealGps;
  final String statusMessage;

  const DriverGpsResult({
    required this.lat,
    required this.lng,
    required this.isRealGps,
    required this.statusMessage,
  });
}

class RoutePlanResult {
  final DriverGpsResult origin;
  final List<ResolvedOrderStop> orderedStops;
  final List<ResolvedOrderStop> unlocatedStops;
  final double totalDistanceKm;

  const RoutePlanResult({
    required this.origin,
    required this.orderedStops,
    required this.unlocatedStops,
    required this.totalDistanceKm,
  });
}

class RouteOptimizerService {
  static const String _cacheKey = 'driver_geo_cache_v1';
  // Default Sanaa center fallback if GPS is disabled or denied
  static const double defaultSanaaLat = 15.3495;
  static const double defaultSanaaLng = 44.1985;

  static Future<Map<String, dynamic>> _loadCache() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cacheKey);
    if (raw == null || raw.isEmpty) return <String, dynamic>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return <String, dynamic>{};
  }

  static Future<void> _saveCache(Map<String, dynamic> cache) async {
    final prefs = await SharedPreferences.getInstance();
    // Keep cache bounded to 400 entries
    if (cache.length > 400) {
      final keys = cache.keys.toList();
      for (var i = 0; i < keys.length - 400; i++) {
        cache.remove(keys[i]);
      }
    }
    await prefs.setString(_cacheKey, jsonEncode(cache));
  }

  /// Gets the driver's current GPS position with graceful fallback to Sanaa center.
  static Future<DriverGpsResult> getCurrentDriverLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const DriverGpsResult(
          lat: defaultSanaaLat,
          lng: defaultSanaaLng,
          isRealGps: false,
          statusMessage: 'خدمة الموقع (GPS) مغلقة — تم الترتيب من وسط صنعاء',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return const DriverGpsResult(
          lat: defaultSanaaLat,
          lng: defaultSanaaLng,
          isRealGps: false,
          statusMessage: 'لم يتم منح إذن الموقع — تم الترتيب من وسط صنعاء',
        );
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 7),
        ),
      );
      return DriverGpsResult(
        lat: pos.latitude,
        lng: pos.longitude,
        isRealGps: true,
        statusMessage: 'تم تحديد موقعك الحالي بنجاح (GPS)',
      );
    } catch (_) {
      // Try last known position before falling back
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) {
          return DriverGpsResult(
            lat: last.latitude,
            lng: last.longitude,
            isRealGps: true,
            statusMessage: 'تم استخدام آخر موقع معروف لك (GPS)',
          );
        }
      } catch (_) {}
      return const DriverGpsResult(
        lat: defaultSanaaLat,
        lng: defaultSanaaLng,
        isRealGps: false,
        statusMessage: 'تعذر تحديد GPS حالياً — تم الترتيب من وسط صنعاء',
      );
    }
  }

  /// Extracts (lat, lng) directly from a Google Maps URL or raw coordinates string.
  static (double, double)? extractCoordsFromText(String text) {
    if (text.trim().isEmpty) return null;

    // 1. @15.3495,44.1985
    final atMatch = RegExp(r'@(-?\d{1,2}\.\d{3,}),\s*(-?\d{1,3}\.\d{3,})').firstMatch(text);
    if (atMatch != null) {
      final lat = double.tryParse(atMatch.group(1)!);
      final lng = double.tryParse(atMatch.group(2)!);
      if (_isValidYemenCoord(lat, lng)) return (lat!, lng!);
    }

    // 2. ?q=15.3495,44.1985 or ll=15.3495,44.1985 or destination=15.3495,44.1985
    final qMatch = RegExp(
      r'(?:[?&](?:q|ll|destination|daddr|sll)=)(-?\d{1,2}\.\d{3,})[,%\s+]+(-?\d{1,3}\.\d{3,})',
      caseSensitive: false,
    ).firstMatch(text);
    if (qMatch != null) {
      final lat = double.tryParse(qMatch.group(1)!);
      final lng = double.tryParse(qMatch.group(2)!);
      if (_isValidYemenCoord(lat, lng)) return (lat!, lng!);
    }

    // 3. !3d15.3495!4d44.1985 (Google Maps data param)
    final dataMatch = RegExp(r'!3d(-?\d{1,2}\.\d{3,})!4d(-?\d{1,3}\.\d{3,})').firstMatch(text);
    if (dataMatch != null) {
      final lat = double.tryParse(dataMatch.group(1)!);
      final lng = double.tryParse(dataMatch.group(2)!);
      if (_isValidYemenCoord(lat, lng)) return (lat!, lng!);
    }

    // 4. Plain coordinates in text (Yemen lat ~12..19, lng ~42..54)
    final plainMatch = RegExp(r'\b(1[2-9]\.\d{3,})\s*[,،\s]\s*(4[2-9]\.\d{3,}|5[0-4]\.\d{3,})\b').firstMatch(text);
    if (plainMatch != null) {
      final lat = double.tryParse(plainMatch.group(1)!);
      final lng = double.tryParse(plainMatch.group(2)!);
      if (_isValidYemenCoord(lat, lng)) return (lat!, lng!);
    }

    return null;
  }

  static bool _isValidYemenCoord(double? lat, double? lng) {
    if (lat == null || lng == null) return false;
    return lat >= 11.5 && lat <= 20.0 && lng >= 41.5 && lng <= 55.0;
  }

  /// Resolves a short Google Maps link (maps.app.goo.gl / goo.gl/maps) via HTTP redirect header.
  static Future<(double, double)?> _resolveShortMapLink(
    String shortUrl,
    Map<String, dynamic> cache,
  ) async {
    final cacheEntry = cache['url:$shortUrl'];
    if (cacheEntry is Map) {
      final lat = (cacheEntry['lat'] as num?)?.toDouble();
      final lng = (cacheEntry['lng'] as num?)?.toDouble();
      if (_isValidYemenCoord(lat, lng)) return (lat!, lng!);
    }

    try {
      final client = http.Client();
      try {
        final req = http.Request('GET', Uri.parse(shortUrl))
          ..followRedirects = false
          ..headers['User-Agent'] = 'LamasatDriverApp/2.3';
        final resp = await client.send(req).timeout(const Duration(seconds: 4));
        final location = resp.headers['location'] ?? '';
        await resp.stream.drain<void>();
        if (location.isNotEmpty) {
          final coords = extractCoordsFromText(Uri.decodeFull(location));
          if (coords != null) {
            cache['url:$shortUrl'] = {'lat': coords.$1, 'lng': coords.$2};
            return coords;
          }
        }
      } finally {
        client.close();
      }
    } catch (_) {}
    return null;
  }

  /// Online geocoding fallback via free OpenStreetMap Nominatim (with local cache).
  static Future<(double, double, String)?> _geocodeViaNominatim(
    String addressText,
    Map<String, dynamic> cache,
  ) async {
    final norm = normalizeArabicAddress(addressText);
    if (norm.length < 3) return null;

    final key = 'nom:$norm';
    final cached = cache[key];
    if (cached is Map) {
      final lat = (cached['lat'] as num?)?.toDouble();
      final lng = (cached['lng'] as num?)?.toDouble();
      final lbl = (cached['label'] ?? norm).toString();
      if (_isValidYemenCoord(lat, lng)) return (lat!, lng!, lbl);
      return null;
    }

    // Build candidate queries: first extracted key landmarks/streets, then cleaned address
    final candidates = <String>[];
    final phraseRegex = RegExp(
      r'(?:شارع|جوله|فندق|مستشفي|حي|سوق|جامعه|كليه|محطه|مسجد|جامع|مول)\s+[\u0621-\u064A0-9]+(?:\s+[\u0621-\u064A0-9]+)?',
    );
    for (final m in phraseRegex.allMatches(norm)) {
      final phrase = m.group(0)?.trim() ?? '';
      if (phrase.length >= 5 && !candidates.contains(phrase)) {
        candidates.add(phrase);
      }
    }
    final cleanedNoCity = norm.replaceAll(RegExp(r'\bصنعاء\b'), '').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (cleanedNoCity.length >= 3 && !candidates.contains(cleanedNoCity)) {
      candidates.add(cleanedNoCity);
    }

    for (final query in candidates.take(3)) {
      try {
        final uri = Uri.https('nominatim.openstreetmap.org', '/search', {
          'q': '$query, صنعاء, اليمن',
          'format': 'json',
          'limit': '1',
          'accept-language': 'ar',
        });
        final resp = await http.get(
          uri,
          headers: {'User-Agent': 'LamasatDriverApp/2.3 (delivery-routing)'},
        ).timeout(const Duration(seconds: 5));
        if (resp.statusCode == 200) {
          final decoded = jsonDecode(resp.body);
          if (decoded is List && decoded.isNotEmpty && decoded.first is Map) {
            final first = decoded.first as Map;
            final lat = double.tryParse(first['lat']?.toString() ?? '');
            final lng = double.tryParse(first['lon']?.toString() ?? '');
            if (_isValidYemenCoord(lat, lng)) {
              final display = (first['name'] ?? first['display_name'] ?? query)
                  .toString()
                  .split(',')
                  .first
                  .trim();
              cache[key] = {'lat': lat, 'lng': lng, 'label': display};
              return (lat!, lng!, display);
            }
          }
        }
      } catch (_) {}
    }
    return null;
  }

  /// Haversine distance between two coordinates in kilometers.
  static double haversineKm(double lat1, double lng1, double lat2, double lng2) {
    const r = 6371.0;
    final dLat = _deg2rad(lat2 - lat1);
    final dLng = _deg2rad(lng2 - lng1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_deg2rad(lat1)) *
            math.cos(_deg2rad(lat2)) *
            math.sin(dLng / 2) *
            math.sin(dLng / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }

  static double _deg2rad(double deg) => deg * (math.pi / 180.0);

  /// Builds an optimized delivery route for open orders using:
  /// Tier 1: Google Maps link / direct coordinates
  /// Tier 2: Local Sanaa offline dictionary
  /// Tier 3 (optional): Online Nominatim geocoding for unmatched addresses
  static Future<RoutePlanResult> buildOptimizedRoute({
    required List<DriverOrder> orders,
    bool resolveShortLinksOnline = true,
    bool useNominatimForUnknown = false,
  }) async {
    final origin = await getCurrentDriverLocation();
    final cache = await _loadCache();
    var cacheDirty = false;

    final located = <ResolvedOrderStop>[];
    final unlocated = <ResolvedOrderStop>[];

    for (final order in orders) {
      final combinedText = '${order.customerAddress} ${order.orderNote ?? ''}'.trim();
      final mapUrl = TextLinkUtils.detectMapLink(order.customerAddress) ??
          TextLinkUtils.detectMapLink(order.orderNote);

      // Tier 1a: Direct coords in text or full Google Maps link
      var coords = extractCoordsFromText(combinedText);
      if (coords == null && mapUrl != null) {
        coords = extractCoordsFromText(Uri.decodeFull(mapUrl));
      }

      // Tier 1b: Short Google Maps link redirect resolution
      if (coords == null &&
          resolveShortLinksOnline &&
          mapUrl != null &&
          (mapUrl.contains('goo.gl') || mapUrl.contains('maps.app'))) {
        final beforeSize = cache.length;
        coords = await _resolveShortMapLink(mapUrl, cache);
        if (cache.length != beforeSize) cacheDirty = true;
      }

      if (coords != null) {
        located.add(ResolvedOrderStop(
          order: order,
          lat: coords.$1,
          lng: coords.$2,
          accuracy: LocationAccuracyLevel.exact,
          matchedLabel: 'موقع دقيق من الخريطة',
          mapUrl: mapUrl ?? 'https://www.google.com/maps/search/?api=1&query=${coords.$1},${coords.$2}',
          distanceFromDriverKm: haversineKm(origin.lat, origin.lng, coords.$1, coords.$2),
        ));
        continue;
      }

      // Tier 2: Offline Sanaa places dictionary
      final localMatch = matchSanaaPlace(combinedText);
      if (localMatch != null) {
        located.add(ResolvedOrderStop(
          order: order,
          lat: localMatch.lat,
          lng: localMatch.lng,
          accuracy: LocationAccuracyLevel.approximate,
          matchedLabel: localMatch.label,
          mapUrl: mapUrl ??
              'https://www.google.com/maps/search/?api=1&query=${localMatch.lat},${localMatch.lng}',
          distanceFromDriverKm: haversineKm(origin.lat, origin.lng, localMatch.lat, localMatch.lng),
        ));
        continue;
      }

      // Tier 3: Optional online Nominatim fallback for unmatched addresses
      if (useNominatimForUnknown && order.customerAddress.trim().isNotEmpty) {
        final beforeSize = cache.length;
        final nom = await _geocodeViaNominatim(order.customerAddress, cache);
        if (cache.length != beforeSize) cacheDirty = true;
        if (nom != null) {
          located.add(ResolvedOrderStop(
            order: order,
            lat: nom.$1,
            lng: nom.$2,
            accuracy: LocationAccuracyLevel.nominatim,
            matchedLabel: nom.$3,
            mapUrl: mapUrl ??
                'https://www.google.com/maps/search/?api=1&query=${nom.$1},${nom.$2}',
            distanceFromDriverKm: haversineKm(origin.lat, origin.lng, nom.$1, nom.$2),
          ));
          continue;
        }
      }

      // Unlocated
      unlocated.add(ResolvedOrderStop(
        order: order,
        accuracy: LocationAccuracyLevel.unknown,
        matchedLabel: 'عنوان غير محدد',
        mapUrl: mapUrl,
      ));
    }

    if (cacheDirty) {
      await _saveCache(cache);
    }

    // Nearest-Neighbor route ordering starting from driver's current location
    final ordered = <ResolvedOrderStop>[];
    final remaining = List<ResolvedOrderStop>.from(located);
    var curLat = origin.lat;
    var curLng = origin.lng;
    var totalKm = 0.0;

    while (remaining.isNotEmpty) {
      var bestIdx = 0;
      var bestDist = double.infinity;
      for (var i = 0; i < remaining.length; i++) {
        final d = haversineKm(curLat, curLng, remaining[i].lat!, remaining[i].lng!);
        if (d < bestDist) {
          bestDist = d;
          bestIdx = i;
        }
      }
      final next = remaining.removeAt(bestIdx);
      totalKm += bestDist;
      ordered.add(next.copyWith(distanceFromPrevKm: bestDist));
      curLat = next.lat!;
      curLng = next.lng!;
    }

    return RoutePlanResult(
      origin: origin,
      orderedStops: ordered,
      unlocatedStops: unlocated,
      totalDistanceKm: totalKm,
    );
  }

  /// Generates a multi-stop Google Maps navigation URL (max 9 stops per batch).
  static String buildGoogleMapsMultiStopUrl({
    required double originLat,
    required double originLng,
    required List<ResolvedOrderStop> stops,
  }) {
    final valid = stops.where((s) => s.hasLocation).take(9).toList();
    if (valid.isEmpty) return '';

    final origin = '$originLat,$originLng';
    final dest = '${valid.last.lat},${valid.last.lng}';
    final params = <String, String>{
      'api': '1',
      'origin': origin,
      'destination': dest,
      'travelmode': 'driving',
    };
    if (valid.length > 1) {
      final waypoints = valid
          .sublist(0, valid.length - 1)
          .map((s) => '${s.lat},${s.lng}')
          .join('|');
      params['waypoints'] = waypoints;
    }
    return Uri.https('www.google.com', '/maps/dir/', params).toString();
  }
}
