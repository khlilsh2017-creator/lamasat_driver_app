import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/connection_models.dart';
import 'lan_discovery_service.dart';

class ApiException implements Exception {
  final int? statusCode;
  final String message;
  final bool isNetworkError;
  final bool isTimeout;

  const ApiException(
    this.message, {
    this.statusCode,
    this.isNetworkError = false,
    this.isTimeout = false,
  });

  @override
  String toString() => message;
}

class ApiClient extends ChangeNotifier {
  static const String defaultTunnelUrl = 'https://cashier.ibnalmukhtar.com';
  static const String defaultLanUrl = 'http://192.168.1.102:3000';

  static const String _keyMode = 'conn_mode_v1';
  static const String _keyLanUrl = 'conn_lan_url_v1';
  static const String _keyTunnelUrl = 'conn_tunnel_url_v1';
  static const String _keySubnetMap = 'conn_subnet_lan_map_v1';

  static const Duration _circuitDuration = Duration(seconds: 18);
  static const Duration _lanRecoveryInterval = Duration(seconds: 60);

  final http.Client _http = http.Client();

  ConnectionMode _mode = ConnectionMode.auto;
  ActiveRoute _activeRoute = ActiveRoute.offline;
  String _lanUrl = defaultLanUrl;
  String _tunnelUrl = defaultTunnelUrl;
  Map<String, String> _subnetLanMap = {};
  String? _currentSubnet;
  String? _phoneLocalIp;
  DateTime? _lastCheckedAt;
  int? _lastLatencyMs;
  String? _authToken;
  bool _isProbing = false;
  bool _isAutoScanningLan = false;
  final Map<String, DateTime> _lastAutoScanBySubnet = {};
  DateTime? _circuitOpenUntil;
  DateTime? _lastLanRecoveryAttempt;
  final Map<String, String> _etagCache = {};
  final Map<String, dynamic> _etagBodyCache = {};

  ConnectionMode get mode => _mode;
  ActiveRoute get activeRoute => _activeRoute;
  String get lanUrl => _lanUrl;
  String get tunnelUrl => _tunnelUrl;
  String? get currentSubnet => _currentSubnet;
  String? get phoneLocalIp => _phoneLocalIp;
  bool get isProbing => _isProbing;
  bool get isAutoScanningLan => _isAutoScanningLan;

  bool get isCircuitOpen =>
      _circuitOpenUntil != null && DateTime.now().isBefore(_circuitOpenUntil!);

  static bool isServerDownStatus(int? code) {
    if (code == null) return false;
    return code == 502 || code == 503 || code == 504 || (code >= 520 && code <= 530);
  }

  String get activeBaseUrl {
    switch (_activeRoute) {
      case ActiveRoute.lan:
        return _effectiveLanUrl;
      case ActiveRoute.tunnel:
        return _tunnelUrl;
      case ActiveRoute.offline:
        return _mode == ConnectionMode.lan ? _effectiveLanUrl : _tunnelUrl;
    }
  }

  String get _effectiveLanUrl {
    if (_currentSubnet != null && _subnetLanMap.containsKey(_currentSubnet)) {
      return _subnetLanMap[_currentSubnet]!;
    }
    return _lanUrl;
  }

  ConnectionStatusSnapshot get snapshot => ConnectionStatusSnapshot(
        mode: _mode,
        activeRoute: _activeRoute,
        lanUrl: _effectiveLanUrl,
        tunnelUrl: _tunnelUrl,
        activeBaseUrl: activeBaseUrl,
        currentSubnet: _currentSubnet,
        phoneLocalIp: _phoneLocalIp,
        isAutoScanningLan: _isAutoScanningLan,
        lastCheckedAt: _lastCheckedAt,
        lastLatencyMs: _lastLatencyMs,
      );

  void setAuthToken(String? token) {
    final next = (token != null && token.trim().isNotEmpty) ? token.trim() : null;
    if (_authToken != next) {
      _authToken = next;
      clearEtagCache();
    }
  }

  void clearEtagCache() {
    _etagCache.clear();
    _etagBodyCache.clear();
  }

  static String normalizeUrl(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return '';
    if (!s.startsWith('http://') && !s.startsWith('https://')) {
      final isLocalIp = RegExp(
        r'^(192\.168\.|10\.|172\.(1[6-9]|2\d|3[0-1])\.|127\.0\.0\.1|localhost)',
      ).hasMatch(s);
      s = isLocalIp ? 'http://$s' : 'https://$s';
    }
    return s.replaceAll(RegExp(r'/+$'), '');
  }

  static bool isLocalUrl(String url) {
    final lower = url.toLowerCase();
    return lower.startsWith('http://192.168.') ||
        lower.startsWith('http://10.') ||
        lower.startsWith('http://172.') ||
        lower.startsWith('http://127.') ||
        lower.startsWith('http://localhost');
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _mode = ConnectionModeX.fromCode(prefs.getString(_keyMode));
    _lanUrl = normalizeUrl(prefs.getString(_keyLanUrl) ?? defaultLanUrl);
    if (_lanUrl.isEmpty) _lanUrl = defaultLanUrl;
    _tunnelUrl = normalizeUrl(prefs.getString(_keyTunnelUrl) ?? defaultTunnelUrl);
    if (_tunnelUrl.isEmpty) _tunnelUrl = defaultTunnelUrl;

    final mapRaw = prefs.getString(_keySubnetMap);
    if (mapRaw != null && mapRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(mapRaw);
        if (decoded is Map) {
          _subnetLanMap =
              decoded.map((k, v) => MapEntry(k.toString(), normalizeUrl(v.toString())));
        }
      } catch (_) {}
    }

    await _refreshPhoneNetworkInfo();
    notifyListeners();
    await checkConnection();
  }

  Future<void> updateSettings({
    ConnectionMode? mode,
    String? lanUrl,
    String? tunnelUrl,
    bool saveToCurrentSubnet = true,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    if (mode != null) {
      _mode = mode;
      await prefs.setString(_keyMode, _mode.code);
    }
    if (lanUrl != null && lanUrl.trim().isNotEmpty) {
      _lanUrl = normalizeUrl(lanUrl);
      await prefs.setString(_keyLanUrl, _lanUrl);
      if (saveToCurrentSubnet) {
        await _refreshPhoneNetworkInfo();
        if (_currentSubnet != null &&
            LanDiscoveryService.urlMatchesSubnet(_lanUrl, _currentSubnet!)) {
          _subnetLanMap[_currentSubnet!] = _lanUrl;
          await prefs.setString(_keySubnetMap, jsonEncode(_subnetLanMap));
        }
      }
    }
    if (tunnelUrl != null && tunnelUrl.trim().isNotEmpty) {
      _tunnelUrl = normalizeUrl(tunnelUrl);
      await prefs.setString(_keyTunnelUrl, _tunnelUrl);
    }
    _resetCircuit();
    notifyListeners();
    await checkConnection();
  }

  Future<void> applyLoginServerUrl(String enteredUrl) async {
    final normalized = normalizeUrl(enteredUrl);
    if (normalized.isEmpty) return;
    if (isLocalUrl(normalized)) {
      await updateSettings(lanUrl: normalized);
    } else {
      await updateSettings(tunnelUrl: normalized);
    }
  }

  Future<LanDiscoveryResult?> discoverAndSaveLan({
    void Function(int scanned, int total)? onProgress,
  }) async {
    final found = await LanDiscoveryService.scanCurrentSubnet(
      preferredUrl: _effectiveLanUrl,
      onProgress: onProgress,
    );
    if (found != null) {
      final prefs = await SharedPreferences.getInstance();
      _currentSubnet = found.subnet;
      _lanUrl = found.url;
      _subnetLanMap[found.subnet] = found.url;
      await prefs.setString(_keyLanUrl, _lanUrl);
      await prefs.setString(_keySubnetMap, jsonEncode(_subnetLanMap));
      _resetCircuit();
      if (_mode != ConnectionMode.tunnel) {
        _activeRoute = ActiveRoute.lan;
        _lastCheckedAt = DateTime.now();
        _lastLatencyMs = found.latencyMs;
      }
      notifyListeners();
    }
    return found;
  }

  Future<void> _refreshPhoneNetworkInfo() async {
    _phoneLocalIp = await LanDiscoveryService.getCurrentLocalIp();
    if (_phoneLocalIp != null) {
      final parts = _phoneLocalIp!.split('.');
      _currentSubnet = parts.length == 4 ? '${parts[0]}.${parts[1]}.${parts[2]}' : null;
    } else {
      _currentSubnet = null;
    }
  }

  bool _shouldAutoScanSubnet(String subnet, {required bool force}) {
    if (force) return true;
    final last = _lastAutoScanBySubnet[subnet];
    if (last == null) return true;
    return DateTime.now().difference(last) > const Duration(seconds: 90);
  }

  Future<LanDiscoveryResult?> _autoScanCurrentSubnet({bool force = false}) async {
    final subnet = _currentSubnet;
    if (subnet == null) return null;
    if (!_shouldAutoScanSubnet(subnet, force: force)) return null;
    if (_isAutoScanningLan) return null;

    _isAutoScanningLan = true;
    _lastAutoScanBySubnet[subnet] = DateTime.now();
    notifyListeners();
    try {
      final found = await LanDiscoveryService.scanCurrentSubnet(
        preferredUrl: _effectiveLanUrl,
      );
      if (found != null) {
        final prefs = await SharedPreferences.getInstance();
        _currentSubnet = found.subnet;
        _lanUrl = found.url;
        _subnetLanMap[found.subnet] = found.url;
        await prefs.setString(_keyLanUrl, _lanUrl);
        await prefs.setString(_keySubnetMap, jsonEncode(_subnetLanMap));
      }
      return found;
    } finally {
      _isAutoScanningLan = false;
      notifyListeners();
    }
  }

  /// Silent LAN Auto-Recovery:
  /// When currently on Tunnel in Auto mode and phone is on Wi-Fi, probe saved LAN every 60s (900ms timeout).
  Future<bool> trySilentLanRecovery() async {
    if (_mode != ConnectionMode.auto || _activeRoute != ActiveRoute.tunnel) return false;
    if (_isProbing || _isAutoScanningLan) return false;
    final now = DateTime.now();
    if (_lastLanRecoveryAttempt != null &&
        now.difference(_lastLanRecoveryAttempt!) < _lanRecoveryInterval) {
      return false;
    }
    _lastLanRecoveryAttempt = now;

    await _refreshPhoneNetworkInfo();
    final subnet = _currentSubnet;
    if (subnet == null) return false;
    if (!LanDiscoveryService.urlMatchesSubnet(_effectiveLanUrl, subnet)) return false;

    final ms = await LanDiscoveryService.probeHealthz(
      _effectiveLanUrl,
      timeout: const Duration(milliseconds: 900),
    );
    if (ms != null) {
      _resetCircuit();
      _activeRoute = ActiveRoute.lan;
      _lastCheckedAt = DateTime.now();
      _lastLatencyMs = ms;
      notifyListeners();
      return true;
    }
    return false;
  }

  Future<ActiveRoute> checkConnection({bool forceAutoLanScan = false}) async {
    if (_isProbing) return _activeRoute;
    _isProbing = true;
    _resetCircuit();
    notifyListeners();

    try {
      await _refreshPhoneNetworkInfo();

      if (_mode == ConnectionMode.lan) {
        var ms = await LanDiscoveryService.probeHealthz(
          _effectiveLanUrl,
          timeout: const Duration(milliseconds: 1800),
        );
        if (ms == null && _currentSubnet != null) {
          final discovered = await _autoScanCurrentSubnet(force: forceAutoLanScan);
          if (discovered != null) {
            ms = discovered.latencyMs;
          }
        }
        _lastCheckedAt = DateTime.now();
        _lastLatencyMs = ms;
        _activeRoute = ms != null ? ActiveRoute.lan : ActiveRoute.offline;
        if (ms == null) _openCircuit();
        return _activeRoute;
      }

      if (_mode == ConnectionMode.tunnel) {
        final ms = await LanDiscoveryService.probeHealthz(
          _tunnelUrl,
          timeout: const Duration(seconds: 6),
        );
        _lastCheckedAt = DateTime.now();
        _lastLatencyMs = ms;
        _activeRoute = ms != null ? ActiveRoute.tunnel : ActiveRoute.offline;
        if (ms == null) _openCircuit();
        return _activeRoute;
      }

      // Smart Auto mode:
      // 1) If phone is on Wi-Fi, check known LAN IP on this exact subnet first (1.5s timeout)
      if (_currentSubnet != null &&
          LanDiscoveryService.urlMatchesSubnet(_effectiveLanUrl, _currentSubnet!)) {
        final lanMs = await LanDiscoveryService.probeHealthz(
          _effectiveLanUrl,
          timeout: const Duration(milliseconds: 1500),
        );
        if (lanMs != null) {
          _activeRoute = ActiveRoute.lan;
          _lastCheckedAt = DateTime.now();
          _lastLatencyMs = lanMs;
          return _activeRoute;
        }
      }

      // 2) Auto-scan phone's Wi-Fi subnet in parallel with Cloudflare Tunnel probe
      if (_currentSubnet != null &&
          _shouldAutoScanSubnet(_currentSubnet!, force: forceAutoLanScan)) {
        final tunnelFuture = LanDiscoveryService.probeHealthz(
          _tunnelUrl,
          timeout: const Duration(seconds: 6),
        );
        final lanFound = await _autoScanCurrentSubnet(force: forceAutoLanScan);
        if (lanFound != null) {
          _activeRoute = ActiveRoute.lan;
          _lastCheckedAt = DateTime.now();
          _lastLatencyMs = lanFound.latencyMs;
          return _activeRoute;
        }
        final tunnelMs = await tunnelFuture;
        _lastCheckedAt = DateTime.now();
        _lastLatencyMs = tunnelMs;
        _activeRoute = tunnelMs != null ? ActiveRoute.tunnel : ActiveRoute.offline;
        if (tunnelMs == null) _openCircuit();
        return _activeRoute;
      }

      // 3) Mobile data or recently scanned non-shop Wi-Fi -> Cloud Tunnel directly
      final tunnelMs = await LanDiscoveryService.probeHealthz(
        _tunnelUrl,
        timeout: const Duration(seconds: 6),
      );
      _lastCheckedAt = DateTime.now();
      _lastLatencyMs = tunnelMs;
      _activeRoute = tunnelMs != null ? ActiveRoute.tunnel : ActiveRoute.offline;
      if (tunnelMs == null) _openCircuit();
      return _activeRoute;
    } finally {
      _isProbing = false;
      notifyListeners();
    }
  }

  Map<String, String> _buildHeaders({String? operationId, bool jsonBody = false}) {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Connection': 'keep-alive',
      'Accept-Encoding': 'gzip',
    };
    if (jsonBody) {
      headers['Content-Type'] = 'application/json; charset=utf-8';
    }
    if (_authToken != null) {
      headers['Authorization'] = 'Bearer $_authToken';
    }
    if (operationId != null && operationId.trim().isNotEmpty) {
      headers['X-Offline-Operation-Id'] = operationId.trim();
    }
    return headers;
  }

  String _pickPrimaryBase() {
    if (_mode == ConnectionMode.lan) return _effectiveLanUrl;
    if (_mode == ConnectionMode.tunnel) return _tunnelUrl;
    if (_activeRoute == ActiveRoute.tunnel) return _tunnelUrl;
    return _effectiveLanUrl;
  }

  Future<dynamic> get(
    String path, {
    Map<String, String>? queryParams,
    bool bypassCircuit = false,
  }) async {
    if (!bypassCircuit && isCircuitOpen) {
      throw const ApiException(
        'السيرفر غير متاح حالياً — جاري الانتظار قبل إعادة المحاولة',
        isNetworkError: true,
      );
    }

    final primaryBase = _pickPrimaryBase();
    final isPrimaryLan = primaryBase == _effectiveLanUrl;
    final timeout = isPrimaryLan && _mode == ConnectionMode.auto
        ? const Duration(seconds: 5)
        : const Duration(seconds: 15);

    try {
      final data = await _executeGet(primaryBase, path, queryParams, timeout);
      _markRouteSuccess(isPrimaryLan ? ActiveRoute.lan : ActiveRoute.tunnel);
      return data;
    } on ApiException catch (e) {
      if (isServerDownStatus(e.statusCode)) {
        if (_mode == ConnectionMode.auto && isPrimaryLan) {
          return await _fallbackGetToTunnel(path, queryParams);
        }
        _markOffline();
        _openCircuit();
      }
      rethrow;
    } on SocketException catch (_) {
      if (_mode == ConnectionMode.auto && isPrimaryLan) {
        return await _fallbackGetToTunnel(path, queryParams);
      }
      _markOffline();
      _openCircuit();
      throw const ApiException('تعذر الاتصال بالسيرفر', isNetworkError: true);
    } on TimeoutException catch (_) {
      if (_mode == ConnectionMode.auto && isPrimaryLan) {
        return await _fallbackGetToTunnel(path, queryParams);
      }
      _markOffline();
      _openCircuit();
      throw const ApiException('انتهت مهلة الاتصال بالسيرفر', isNetworkError: true, isTimeout: true);
    } on http.ClientException catch (_) {
      if (_mode == ConnectionMode.auto && isPrimaryLan) {
        return await _fallbackGetToTunnel(path, queryParams);
      }
      _markOffline();
      _openCircuit();
      throw const ApiException('انقطع الاتصال بالشبكة', isNetworkError: true);
    }
  }

  Future<dynamic> _fallbackGetToTunnel(String path, Map<String, String>? queryParams) async {
    try {
      final data = await _executeGet(_tunnelUrl, path, queryParams, const Duration(seconds: 15));
      _markRouteSuccess(ActiveRoute.tunnel);
      return data;
    } on ApiException catch (e) {
      if (isServerDownStatus(e.statusCode)) {
        _markOffline();
        _openCircuit();
      }
      rethrow;
    } on SocketException {
      _markOffline();
      _openCircuit();
      throw const ApiException('لا يوجد اتصال بالإنترنت أو بالسيرفر المحلي', isNetworkError: true);
    } on TimeoutException {
      _markOffline();
      _openCircuit();
      throw const ApiException('انتهت مهلة الاتصال بالسيرفر السحابي', isNetworkError: true, isTimeout: true);
    } on http.ClientException {
      _markOffline();
      _openCircuit();
      throw const ApiException('تعذر الاتصال بالسيرفر السحابي', isNetworkError: true);
    }
  }

  Future<dynamic> _executeGet(
    String baseUrl,
    String path,
    Map<String, String>? queryParams,
    Duration timeout,
  ) async {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    var uri = Uri.parse('$baseUrl$normalizedPath');
    if (queryParams != null && queryParams.isNotEmpty) {
      uri = uri.replace(queryParameters: {...uri.queryParameters, ...queryParams});
    }
    final cacheKey = uri.toString();
    final headers = _buildHeaders();
    final cachedEtag = _etagCache[cacheKey];
    if (cachedEtag != null && _etagBodyCache.containsKey(cacheKey)) {
      headers['If-None-Match'] = cachedEtag;
    }

    final res = await _http.get(uri, headers: headers).timeout(timeout);
    if (res.statusCode == 304 && _etagBodyCache.containsKey(cacheKey)) {
      return _etagBodyCache[cacheKey];
    }

    final decoded = _handleResponse(res);
    final newEtag = res.headers['etag']?.trim();
    if (newEtag != null && newEtag.isNotEmpty) {
      if (_etagCache.length >= 60 && !_etagCache.containsKey(cacheKey)) {
        final oldestKey = _etagCache.keys.first;
        _etagCache.remove(oldestKey);
        _etagBodyCache.remove(oldestKey);
      }
      _etagCache[cacheKey] = newEtag;
      _etagBodyCache[cacheKey] = decoded;
    }
    return decoded;
  }

  /// Write-safe POST:
  /// Only auto-fails over from LAN -> Tunnel on SocketException or server-down (502/503/504/520..530).
  /// NEVER auto-fails over on TimeoutException to prevent duplicate commits!
  Future<dynamic> post(
    String path,
    Map<String, dynamic> body, {
    String? operationId,
    bool bypassCircuit = false,
  }) async {
    if (!bypassCircuit && isCircuitOpen) {
      throw const ApiException(
        'السيرفر غير متاح حالياً — تم حفظ العملية في طابور الأوفلاين',
        isNetworkError: true,
      );
    }

    final primaryBase = _pickPrimaryBase();
    final isPrimaryLan = primaryBase == _effectiveLanUrl;

    try {
      final data = await _executePost(
        primaryBase,
        path,
        body,
        operationId: operationId,
        timeout: const Duration(seconds: 20),
      );
      _markRouteSuccess(isPrimaryLan ? ActiveRoute.lan : ActiveRoute.tunnel);
      return data;
    } on ApiException catch (e) {
      if (isServerDownStatus(e.statusCode)) {
        if (_mode == ConnectionMode.auto && isPrimaryLan) {
          return await _fallbackPostToTunnel(path, body, operationId: operationId);
        }
        _markOffline();
        _openCircuit();
      }
      rethrow;
    } on SocketException {
      if (_mode == ConnectionMode.auto && isPrimaryLan) {
        return await _fallbackPostToTunnel(path, body, operationId: operationId);
      }
      _markOffline();
      _openCircuit();
      throw const ApiException('تعذر الوصول إلى السيرفر', isNetworkError: true);
    } on TimeoutException {
      // Do NOT auto-failover on TimeoutException to prevent duplicate commits
      throw const ApiException(
        'انتهت مهلة الاستجابة من السيرفر؛ يرجى التحقق من حالة الطلب قبل إعادة المحاولة',
        isNetworkError: true,
        isTimeout: true,
      );
    } on http.ClientException {
      _markOffline();
      _openCircuit();
      throw const ApiException('انقطع الاتصال أثناء إرسال البيانات', isNetworkError: true);
    }
  }

  Future<dynamic> _fallbackPostToTunnel(
    String path,
    Map<String, dynamic> body, {
    String? operationId,
  }) async {
    try {
      final data = await _executePost(
        _tunnelUrl,
        path,
        body,
        operationId: operationId,
        timeout: const Duration(seconds: 20),
      );
      _markRouteSuccess(ActiveRoute.tunnel);
      return data;
    } on ApiException catch (e) {
      if (isServerDownStatus(e.statusCode)) {
        _markOffline();
        _openCircuit();
      }
      rethrow;
    } on SocketException {
      _markOffline();
      _openCircuit();
      throw const ApiException('لا يوجد اتصال بالإنترنت أو بالسيرفر المحلي', isNetworkError: true);
    } on TimeoutException {
      throw const ApiException('انتهت مهلة إرسال العملية للسحابي', isNetworkError: true, isTimeout: true);
    } on http.ClientException {
      _markOffline();
      _openCircuit();
      throw const ApiException('انقطع الاتصال أثناء إرسال العملية للسحابي', isNetworkError: true);
    }
  }

  Future<dynamic> _executePost(
    String baseUrl,
    String path,
    Map<String, dynamic> body, {
    String? operationId,
    required Duration timeout,
  }) async {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final uri = Uri.parse('$baseUrl$normalizedPath');
    final res = await _http
        .post(
          uri,
          headers: _buildHeaders(operationId: operationId, jsonBody: true),
          body: jsonEncode(body),
        )
        .timeout(timeout);
    final decoded = _handleResponse(res);
    clearEtagCache();
    return decoded;
  }

  dynamic _handleResponse(http.Response res) {
    final bodyStr = utf8.decode(res.bodyBytes);
    dynamic decoded;
    if (bodyStr.trim().isNotEmpty) {
      try {
        decoded = jsonDecode(bodyStr);
      } catch (_) {
        decoded = {'raw': bodyStr};
      }
    }

    if (res.statusCode >= 200 && res.statusCode < 300) {
      return decoded;
    }

    String msg = 'خطأ من السيرفر (${res.statusCode})';
    if (decoded is Map) {
      msg = (decoded['error'] ?? decoded['message'] ?? msg).toString();
    }

    if (isServerDownStatus(res.statusCode)) {
      throw ApiException(
        'سيرفر المحل غير متصل حالياً (${res.statusCode})',
        statusCode: res.statusCode,
        isNetworkError: true,
      );
    }

    throw ApiException(msg, statusCode: res.statusCode);
  }

  void _openCircuit() {
    _circuitOpenUntil = DateTime.now().add(_circuitDuration);
  }

  void _resetCircuit() {
    _circuitOpenUntil = null;
  }

  void _markRouteSuccess(ActiveRoute route) {
    _resetCircuit();
    if (_activeRoute != route) {
      _activeRoute = route;
      _lastCheckedAt = DateTime.now();
      notifyListeners();
    }
  }

  void _markOffline() {
    if (_activeRoute != ActiveRoute.offline) {
      _activeRoute = ActiveRoute.offline;
      _lastCheckedAt = DateTime.now();
      notifyListeners();
    }
  }

  String resolveMediaUrl(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('data:')) {
      return trimmed;
    }
    final normalized = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '$activeBaseUrl$normalized';
  }

  @override
  void dispose() {
    _http.close();
    super.dispose();
  }
}
