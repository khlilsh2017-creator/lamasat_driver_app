import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/display_settings.dart';
import '../models/driver_models.dart';

class OfflineCacheService {
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  static const String _secureKeyToken = 'driver_auth_token_secure_v1';
  static const String _keyKnownStoreAlertIds = 'driver_known_store_alert_ids_v1';
  static const String _keySession = 'driver_session_v1';
  static const String _keyOrders = 'driver_orders_cache_v1';
  static const String _keyAccount = 'driver_account_cache_v1';
  static const String _keyReturns = 'driver_returns_cache_v1';
  static const String _keyWallets = 'driver_wallets_cache_v1';
  static const String _keyCurrencies = 'driver_currencies_cache_v1';
  static const String _keySummaryPrefix = 'driver_summary_cache_v1_';
  static const String _keyPreparedMap = 'driver_prepared_items_v1';
  static const String _keyThemeMode = 'driver_theme_mode_v1';
  static const String _keyDisplaySettings = 'driver_display_settings_v2';
  static const String _keyFilterStatus = 'driver_filter_status_v1';
  static const String _keyFilterPeriod = 'driver_filter_period_v1';
  static const String _keyWelcomeDate = 'driver_welcome_shown_date_v1';
  static const String _keyLastSync = 'driver_last_cache_sync_v1';

  Future<UserSession?> loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keySession);
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = Map<String, dynamic>.from(jsonDecode(raw));
      String? secureToken;
      try {
        secureToken = await _secureStorage.read(key: _secureKeyToken);
      } catch (_) {}

      final legacyToken = (map['token'] ?? '').toString().trim();

      // Seamless one-time migration from SharedPreferences to FlutterSecureStorage
      if ((secureToken == null || secureToken.isEmpty) && legacyToken.isNotEmpty) {
        secureToken = legacyToken;
        try {
          await _secureStorage.write(key: _secureKeyToken, value: legacyToken);
          final stripped = Map<String, dynamic>.from(map)..remove('token');
          await prefs.setString(_keySession, jsonEncode(stripped));
        } catch (_) {}
      }

      final effectiveToken = (secureToken != null && secureToken.isNotEmpty)
          ? secureToken
          : legacyToken;
      if (effectiveToken.isEmpty) return null;

      map['token'] = effectiveToken;
      return UserSession.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSession(UserSession session) async {
    final prefs = await SharedPreferences.getInstance();
    final metaOnly = Map<String, dynamic>.from(session.toJson());
    try {
      await _secureStorage.write(key: _secureKeyToken, value: session.token);
      metaOnly.remove('token');
    } catch (_) {
      // Fallback: keep token in SharedPreferences only if keystore hardware fails
    }
    await prefs.setString(_keySession, jsonEncode(metaOnly));
  }

  Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      await _secureStorage.delete(key: _secureKeyToken);
    } catch (_) {}
    await prefs.remove(_keySession);
    await prefs.remove(_keyOrders);
    await prefs.remove(_keyAccount);
    await prefs.remove(_keyReturns);
    await prefs.remove(_keyKnownStoreAlertIds);
  }

  Future<Set<int>> loadKnownStoreAlertIds() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyKnownStoreAlertIds);
    if (raw == null || raw.isEmpty) return <int>{};
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => parseInt(e)).where((id) => id > 0).toSet();
    } catch (_) {
      return <int>{};
    }
  }

  Future<void> saveKnownStoreAlertIds(Set<int> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyKnownStoreAlertIds, jsonEncode(ids.toList()));
  }

  Future<List<DriverOrder>> loadOrders() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyOrders);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.whereType<Map>().map((e) => DriverOrder.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveOrders(List<DriverOrder> orders) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyOrders, jsonEncode(orders.map((e) => e.toJson()).toList()));
    await prefs.setString(_keyLastSync, DateTime.now().toIso8601String());
  }

  Future<DateTime?> loadLastCacheSync() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyLastSync);
    return raw != null ? DateTime.tryParse(raw) : null;
  }

  Future<DriverAccount> loadAccount() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyAccount);
    if (raw == null || raw.isEmpty) return const DriverAccount();
    try {
      return DriverAccount.fromJson(Map<String, dynamic>.from(jsonDecode(raw)));
    } catch (_) {
      return const DriverAccount();
    }
  }

  Future<void> saveAccount(DriverAccount account) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyAccount, jsonEncode(account.toJson()));
  }

  Future<List<ReturnRequest>> loadReturns() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyReturns);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.whereType<Map>().map((e) => ReturnRequest.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveReturns(List<ReturnRequest> returns) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyReturns, jsonEncode(returns.map((e) => e.toJson()).toList()));
  }

  Future<List<WalletModel>> loadWallets() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyWallets);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.whereType<Map>().map((e) => WalletModel.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveWallets(List<WalletModel> wallets) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyWallets, jsonEncode(wallets.map((e) => e.toJson()).toList()));
  }

  Future<List<CurrencyModel>> loadCurrencies() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyCurrencies);
    if (raw == null || raw.isEmpty) return [CurrencyModel.fallbackBase];
    try {
      final list = jsonDecode(raw) as List;
      final parsed = list.whereType<Map>().map((e) => CurrencyModel.fromJson(Map<String, dynamic>.from(e))).toList();
      return parsed.isEmpty ? [CurrencyModel.fallbackBase] : parsed;
    } catch (_) {
      return [CurrencyModel.fallbackBase];
    }
  }

  Future<void> saveCurrencies(List<CurrencyModel> currencies) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyCurrencies, jsonEncode(currencies.map((e) => e.toJson()).toList()));
  }

  Future<DriverSummary?> loadSummary(String period) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_keySummaryPrefix$period');
    if (raw == null || raw.isEmpty) return null;
    try {
      return DriverSummary.fromJson(Map<String, dynamic>.from(jsonDecode(raw)));
    } catch (_) {
      return null;
    }
  }

  Future<void> saveSummary(String period, DriverSummary summary) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_keySummaryPrefix$period', jsonEncode(summary.toJson()));
  }

  Future<Map<int, Set<String>>> loadPreparedMap() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyPreparedMap);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final result = <int, Set<String>>{};
      decoded.forEach((key, value) {
        final orderId = int.tryParse(key);
        if (orderId != null && value is List) {
          result[orderId] = value.map((e) => e.toString()).toSet();
        }
      });
      return result;
    } catch (_) {
      return {};
    }
  }

  Future<void> savePreparedMap(Map<int, Set<String>> map) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = <String, List<String>>{};
    map.forEach((orderId, items) {
      if (items.isNotEmpty) {
        encoded[orderId.toString()] = items.toList();
      }
    });
    await prefs.setString(_keyPreparedMap, jsonEncode(encoded));
  }

  Future<ThemeMode> loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    switch (prefs.getString(_keyThemeMode)) {
      case 'dark':
        return ThemeMode.dark;
      case 'light':
        return ThemeMode.light;
      default:
        return ThemeMode.system;
    }
  }

  Future<void> saveThemeMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    final value = mode == ThemeMode.dark
        ? 'dark'
        : mode == ThemeMode.light
            ? 'light'
            : 'system';
    await prefs.setString(_keyThemeMode, value);
  }

  Future<DisplaySettings> loadDisplaySettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyDisplaySettings);
    if (raw == null || raw.isEmpty) return const DisplaySettings();
    try {
      return DisplaySettings.fromJson(Map<String, dynamic>.from(jsonDecode(raw)));
    } catch (_) {
      return const DisplaySettings();
    }
  }

  Future<void> saveDisplaySettings(DisplaySettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyDisplaySettings, jsonEncode(settings.toJson()));
  }

  Future<({String status, String period})> loadFilters() async {
    final prefs = await SharedPreferences.getInstance();
    return (
      status: prefs.getString(_keyFilterStatus) ?? '',
      period: prefs.getString(_keyFilterPeriod) ?? 'all',
    );
  }

  Future<void> saveFilters({required String status, required String period}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyFilterStatus, status);
    await prefs.setString(_keyFilterPeriod, period);
  }

  Future<bool> shouldShowWelcomeToday() async {
    final prefs = await SharedPreferences.getInstance();
    final today = DateTime.now().toIso8601String().substring(0, 10);
    return prefs.getString(_keyWelcomeDate) != today;
  }

  Future<void> markWelcomeShownToday() async {
    final prefs = await SharedPreferences.getInstance();
    final today = DateTime.now().toIso8601String().substring(0, 10);
    await prefs.setString(_keyWelcomeDate, today);
  }
}
