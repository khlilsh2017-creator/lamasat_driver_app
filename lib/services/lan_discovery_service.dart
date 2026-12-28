import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;

class LanDiscoveryResult {
  final String url;
  final String subnet;
  final int latencyMs;

  const LanDiscoveryResult({
    required this.url,
    required this.subnet,
    required this.latencyMs,
  });
}

class LanDiscoveryService {
  static const int defaultPort = 3000;
  static final http.Client _http = http.Client();

  static bool urlMatchesSubnet(String url, String subnet) {
    final host = Uri.tryParse(url.trim())?.host ?? '';
    return host.isNotEmpty && host.startsWith('$subnet.');
  }

  static Future<String?> getCurrentLocalIp() async {
    try {
      final interfaces = await NetworkInterface.list(
        includeLinkLocal: false,
        type: InternetAddressType.IPv4,
      );
      for (final iface in interfaces) {
        final name = iface.name.toLowerCase();
        if (name.contains('lo') ||
            name.contains('rmnet') ||
            name.contains('ccmni') ||
            name.contains('pdp') ||
            name.contains('tun') ||
            name.contains('ppp') ||
            name.contains('dummy')) {
          continue;
        }
        for (final addr in iface.addresses) {
          final ip = addr.address;
          if (_isPrivateIpv4(ip)) {
            return ip;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<String?> getCurrentSubnet() async {
    final ip = await getCurrentLocalIp();
    if (ip == null) return null;
    final parts = ip.split('.');
    if (parts.length != 4) return null;
    return '${parts[0]}.${parts[1]}.${parts[2]}';
  }

  static bool _isPrivateIpv4(String ip) {
    return ip.startsWith('192.168.') ||
        ip.startsWith('10.') ||
        RegExp(r'^172\.(1[6-9]|2\d|3[0-1])\.').hasMatch(ip);
  }

  static Future<int?> probeHealthz(
    String baseUrl, {
    Duration timeout = const Duration(seconds: 2),
  }) async {
    final clean = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.tryParse('$clean/healthz');
    if (uri == null) return null;
    final sw = Stopwatch()..start();
    try {
      final res = await _http
          .get(
            uri,
            headers: const {
              'Accept': 'application/json',
              'Connection': 'keep-alive',
              'Accept-Encoding': 'gzip',
            },
          )
          .timeout(timeout);
      sw.stop();
      if (res.statusCode == 200) {
        final bodyStr = utf8.decode(res.bodyBytes).trim();
        if (bodyStr.isEmpty) return null;
        final decoded = jsonDecode(bodyStr);
        if (decoded is Map &&
            decoded['status']?.toString().trim().toLowerCase() == 'ok') {
          return sw.elapsedMilliseconds;
        }
      }
    } catch (_) {}
    return null;
  }

  static Future<LanDiscoveryResult?> scanCurrentSubnet({
    String? preferredUrl,
    int port = defaultPort,
    void Function(int scanned, int total)? onProgress,
  }) async {
    final subnet = await getCurrentSubnet();
    if (subnet == null) return null;

    // 1. Check preferred URL first if its host actually belongs to this exact subnet
    if (preferredUrl != null && urlMatchesSubnet(preferredUrl, subnet)) {
      final ms = await probeHealthz(
        preferredUrl,
        timeout: const Duration(milliseconds: 1400),
      );
      if (ms != null) {
        return LanDiscoveryResult(
          url: preferredUrl.replaceAll(RegExp(r'/+$'), ''),
          subnet: subnet,
          latencyMs: ms,
        );
      }
    }

    // 2. Prioritize common static IPs (e.g. .100-.120, .2-.30) then scan the rest
    final orderedHosts = <int>[];
    final seen = <int>{};
    void addRange(int start, int end) {
      for (var i = start; i <= end; i++) {
        if (seen.add(i)) orderedHosts.add(i);
      }
    }

    addRange(100, 120);
    addRange(2, 30);
    addRange(121, 254);
    addRange(31, 99);
    addRange(1, 1);

    const batchSize = 36;
    var scanned = 0;
    final total = orderedHosts.length;

    for (var i = 0; i < orderedHosts.length; i += batchSize) {
      final batch = orderedHosts.sublist(
        i,
        i + batchSize > orderedHosts.length ? orderedHosts.length : i + batchSize,
      );

      final futures = batch.map((host) async {
        final candidate = 'http://$subnet.$host:$port';
        try {
          final socket = await Socket.connect(
            '$subnet.$host',
            port,
            timeout: const Duration(milliseconds: 280),
          );
          socket.destroy();
          final ms = await probeHealthz(
            candidate,
            timeout: const Duration(milliseconds: 1500),
          );
          if (ms != null) {
            return LanDiscoveryResult(url: candidate, subnet: subnet, latencyMs: ms);
          }
        } catch (_) {}
        return null;
      }).toList();

      final results = await Future.wait(futures);
      scanned += batch.length;
      onProgress?.call(scanned, total);

      for (final hit in results) {
        if (hit != null) {
          return hit;
        }
      }
    }

    return null;
  }
}
