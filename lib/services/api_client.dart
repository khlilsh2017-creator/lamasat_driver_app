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

  ConnectionMode _mode = ConnectionMode.auto;
  ActiveRoute _activeRoute = ActiveRoute.offline;
  String _lanUrl = defaultLanUrl;
  String _tunnelUrl = defaultTunnelUrl;
  Map<String, String> _subnetLanMap = {};
  String? _currentSubnet;
  DateTime? _lastCheckedAt;
  int? _lastLatencyMs;
  String? _authToken;
  bool _isProbing = false;

  ConnectionMode get mode => _mode;
  ActiveRoute get activeRoute => _activeRoute;
  String get lanUrl => _lanUrl;
  String get tunnelUrl => _tunnelUrl;
  String? get currentSubnet => _currentSubnet;
  bool get isProbing => _isProbing;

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
        lastCheckedAt: _lastCheckedAt,
        lastLatencyMs: _lastLatencyMs,
      );

  void setAuthToken(String? token) {
    _authToken = (token != null && token.trim().isNotEmpty) ? token.trim() : null;
  }

  static String normalizeUrl(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return '';
    if (!s.startsWith('http://') && !s.startsWith('https://')) {
      final isLocalIp = RegExp(r'^(192\.168\.|10\.|172\.(1[6-9]|2\d|3[0-1])\.|127\.0\.0\.1|localhost)').hasMatch(s);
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
          _subnetLanMap = decoded.map((k, v) => MapEntry(k.toString(), normalizeUrl(v.toString())));
        }
      } catch (_) {}
    }

    _currentSubnet = await LanDiscoveryService.getCurrentSubnet();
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
        _currentSubnet = await LanDiscoveryService.getCurrentSubnet();
        if (_currentSubnet != null && _lanUrl.contains(_currentSubnet!)) {
          _subnetLanMap[_currentSubnet!] = _lanUrl;
          await prefs.setString(_keySubnetMap, jsonEncode(_subnetLanMap));
        }
      }
    }
    if (tunnelUrl != null && tunnelUrl.trim().isNotEmpty) {
      _tunnelUrl = normalizeUrl(tunnelUrl);
      await prefs.setString(_keyTunnelUrl, _tunnelUrl);
    }
    notifyListeners();
    await checkConnection();
  }

  /// Called from LoginScreen when user enters a custom server URL;
  /// preserves ConnectionMode.auto while routing local vs. tunnel URL cleanly.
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
      if (_mode != ConnectionMode.tunnel) {
        _activeRoute = ActiveRoute.lan;
        _lastCheckedAt = DateTime.now();
        _lastLatencyMs = found.latencyMs;
      }
      notifyListeners();
    }
    return found;
  }

  Future<ActiveRoute> checkConnection() async {
    if (_isProbing) return _activeRoute;
    _isProbing = true;
    notifyListeners();

    try {
      _currentSubnet = await LanDiscoveryService.getCurrentSubnet();

      if (_mode == ConnectionMode.lan) {
        final ms = await LanDiscoveryService.probeHealthz(
          _effectiveLanUrl,
          timeout: const Duration(seconds: 3),
        );
        _lastCheckedAt = DateTime.now();
        _lastLatencyMs = ms;
        _activeRoute = ms != null ? ActiveRoute.lan : ActiveRoute.offline;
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
        return _activeRoute;
      }

      // Smart Auto mode: test LAN first (short 3s timeout), fallback to Cloudflare Tunnel
      final lanMs = await LanDiscoveryService.probeHealthz(
        _effectiveLanUrl,
        timeout: const Duration(seconds: 3),
      );
      if (lanMs != null) {
        _activeRoute = ActiveRoute.lan;
        _lastCheckedAt = DateTime.now();
        _lastLatencyMs = lanMs;
        return _activeRoute;
      }

      final tunnelMs = await LanDiscoveryService.probeHealthz(
        _tunnelUrl,
        timeout: const Duration(seconds: 6),
      );
      _lastCheckedAt = DateTime.now();
      _lastLatencyMs = tunnelMs;
      _activeRoute = tunnelMs != null ? ActiveRoute.tunnel : ActiveRoute.offline;
      return _activeRoute;
    } finally {
      _isProbing = false;
      notifyListeners();
    }
  }

  Map<String, String> _buildHeaders({String? operationId, bool jsonBody = false}) {
    final headers = <String, String>{
      'Accept': 'application/json',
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

  Future<dynamic> get(String path, {Map<String, String>? queryParams}) async {
    final primaryBase = _pickPrimaryBase();
    final isPrimaryLan = primaryBase == _effectiveLanUrl;
    final timeout = isPrimaryLan && _mode == ConnectionMode.auto
        ? const Duration(seconds: 5)
        : const Duration(seconds: 15);

    try {
      final data = await _executeGet(primaryBase, path, queryParams, timeout);
      _markRouteSuccess(isPrimaryLan ? ActiveRoute.lan : ActiveRoute.tunnel);
      return data;
    } on SocketException catch (_) {
      if (_mode == ConnectionMode.auto && isPrimaryLan) {
        return await _fallbackGetToTunnel(path, queryParams);
      }
      _markOffline();
      throw const ApiException('تعذر الاتصال بالسيرفر', isNetworkError: true);
    } on TimeoutException catch (_) {
      if (_mode == ConnectionMode.auto && isPrimaryLan) {
        return await _fallbackGetToTunnel(path, queryParams);
      }
      _markOffline();
      throw const ApiException('انتهت مهلة الاتصال بالسيرفر', isNetworkError: true, isTimeout: true);
    } on http.ClientException catch (_) {
      if (_mode == ConnectionMode.auto && isPrimaryLan) {
        return await _fallbackGetToTunnel(path, queryParams);
      }
      _markOffline();
      throw const ApiException('انقطع الاتصال بالشبكة', isNetworkError: true);
    }
  }

  Future<dynamic> _fallbackGetToTunnel(String path, Map<String, String>? queryParams) async {
    try {
      final data = await _executeGet(_tunnelUrl, path, queryParams, const Duration(seconds: 15));
      _markRouteSuccess(ActiveRoute.tunnel);
      return data;
    } on SocketException {
      _markOffline();
      throw const ApiException('لا يوجد اتصال بالإنترنت أو بالسيرفر المحلي', isNetworkError: true);
    } on TimeoutException {
      _markOffline();
      throw const ApiException('انتهت مهلة الاتصال بالسيرفر السحابي', isNetworkError: true, isTimeout: true);
    } on http.ClientException {
      _markOffline();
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
    final res = await http.get(uri, headers: _buildHeaders()).timeout(timeout);
    return _handleResponse(res);
  }

  /// Write-safe POST:
  /// Only auto-fails over from LAN -> Tunnel on SocketException (unreachable before sending data).
  /// NEVER auto-fails over on TimeoutException to prevent duplicate commits!
  Future<dynamic> post(
    String path,
    Map<String, dynamic> body, {
    String? operationId,
  }) async {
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
    } on SocketException {
      if (_mode == ConnectionMode.auto && isPrimaryLan) {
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
        } on SocketException {
          _markOffline();
          throw const ApiException('لا يوجد اتصال بالإنترنت أو بالسيرفر المحلي', isNetworkError: true);
        } on TimeoutException {
          throw const ApiException('انتهت مهلة إرسال العملية للسحابي', isNetworkError: true, isTimeout: true);
        }
      }
      _markOffline();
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
      throw const ApiException('انقطع الاتصال أثناء إرسال البيانات', isNetworkError: true);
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
    final res = await http
        .post(
          uri,
          headers: _buildHeaders(operationId: operationId, jsonBody: true),
          body: jsonEncode(body),
        )
        .timeout(timeout);
    return _handleResponse(res);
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
    throw ApiException(msg, statusCode: res.statusCode);
  }

  void _markRouteSuccess(ActiveRoute route) {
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
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://') || trimmed.startsWith('data:')) {
      return trimmed;
    }
    final normalized = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '$activeBaseUrl$normalized';
  }
}
