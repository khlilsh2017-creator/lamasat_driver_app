import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import '../models/connection_models.dart';
import '../models/display_settings.dart';
import '../models/driver_models.dart';
import '../utils/financial_utils.dart';
import '../utils/text_link_utils.dart';
import 'api_client.dart';
import 'fcm_service.dart';
import 'notification_service.dart';
import 'offline_cache_service.dart';
import 'offline_queue_service.dart';
import 'order_diff_service.dart';

class ActionResult {
  final bool success;
  final bool queuedOffline;
  final String message;

  const ActionResult({
    required this.success,
    this.queuedOffline = false,
    required this.message,
  });
}

class DashboardPeriodStats {
  final int deliveriesCount;
  final double totalFees;
  final double totalCollected;
  final double totalPaidToShop;

  const DashboardPeriodStats({
    required this.deliveriesCount,
    required this.totalFees,
    required this.totalCollected,
    required this.totalPaidToShop,
  });
}

class DriverController extends ChangeNotifier {
  final ApiClient apiClient;
  final OfflineCacheService cache;
  late final OfflineQueueService queue;

  UserSession? _session;
  List<DriverOrder> _orders = [];
  DriverAccount _account = const DriverAccount();
  List<ReturnRequest> _returnRequests = [];
  List<WalletModel> _wallets = [];
  List<CurrencyModel> _currencies = [CurrencyModel.fallbackBase];
  final Map<String, DriverSummary> _summaries = {};
  Map<int, Set<String>> _preparedMap = {};

  ThemeMode _themeMode = ThemeMode.system;
  DisplaySettings _displaySettings = const DisplaySettings();
  String _statusFilter = '';
  String _periodFilter = 'all';
  bool _isBootstrapping = true;
  bool _isLoadingOrders = false;
  bool _isLoadingReturns = false;
  bool _isLoadingSummary = false;
  DateTime? _lastCacheSync;
  String? _lastError;

  final Set<int> _knownOrderIds = {};
  List<StorePendingAlert> _storePendingAlerts = [];
  final Set<int> _knownStoreAlertIds = {};
  final Set<int> _submittingOrderIds = {};

  List<StorePendingAlert> get storePendingAlerts => _storePendingAlerts;
  final Set<int> _expandedItemOrderIds = {};
  final List<OrderChangeAlert> _pendingAlerts = [];
  bool _hasInitialOrderSnapshot = false;

  bool isOrderSubmitting(int orderId) => _submittingOrderIds.contains(orderId);
  bool isOrderItemsExpanded(int orderId) => _expandedItemOrderIds.contains(orderId);

  void toggleOrderItemsExpanded(int orderId) {
    if (_expandedItemOrderIds.contains(orderId)) {
      _expandedItemOrderIds.remove(orderId);
    } else {
      _expandedItemOrderIds.add(orderId);
    }
    notifyListeners();
  }

  bool get hasPendingAlerts => _pendingAlerts.isNotEmpty;

  OrderChangeAlert? consumeNextAlert() {
    if (_pendingAlerts.isEmpty) return null;
    return _pendingAlerts.removeAt(0);
  }
  Timer? _pollingTimer;
  Duration? _activePollingInterval;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  DriverController({
    required this.apiClient,
    required this.cache,
  }) {
    queue = OfflineQueueService(apiClient: apiClient);
    apiClient.addListener(_onChildChanged);
    queue.addListener(_onChildChanged);
  }

  Duration get _desiredPollingInterval => apiClient.activeRoute == ActiveRoute.tunnel
      ? const Duration(seconds: 45)
      : const Duration(seconds: 20);

  void _onChildChanged() {
    if (_pollingTimer != null && isLoggedIn && _activePollingInterval != _desiredPollingInterval) {
      _startPolling();
    }
    notifyListeners();
  }

  UserSession? get session => _session;
  bool get isLoggedIn => _session != null && _session!.token.isNotEmpty;
  bool get isBootstrapping => _isBootstrapping;
  bool get isLoadingOrders => _isLoadingOrders;
  bool get isLoadingReturns => _isLoadingReturns;
  bool get isLoadingSummary => _isLoadingSummary;
  DateTime? get lastCacheSync => _lastCacheSync;
  String? get lastError => _lastError;

  ThemeMode get themeMode => _themeMode;
  DisplaySettings get displaySettings => _displaySettings;
  String get statusFilter => _statusFilter;
  String get periodFilter => _periodFilter;

  List<DriverOrder> get allOrders => queue.overlayOnOrders(_orders);
  DriverAccount get account => _account;
  List<ReturnRequest> get returnRequests => queue.overlayOnReturns(_returnRequests);
  List<WalletModel> get wallets => _wallets;
  List<CurrencyModel> get currencies => _currencies.isEmpty ? [CurrencyModel.fallbackBase] : _currencies;

  CurrencyModel get baseCurrency {
    for (final c in currencies) {
      if (c.isBase) return c;
    }
    return currencies.first;
  }

  int get pendingReturnsCount =>
      returnRequests.where((r) => r.status == 'pending' && !r.hasPendingSync).length;

  int get activePendingOrdersCount => activeOrdersForPeriod().length;

  List<DriverOrder> get activePendingOrders => activeOrdersForPeriod();

  List<DriverOrder> activeOrdersForPeriod([String? period]) {
    final target = period ?? _periodFilter;
    return allOrders
        .where((o) => _matchesPeriod(o, target) && FinancialUtils.isActivePendingOrder(o))
        .toList();
  }

  int get currentPeriodTotalOrdersCount =>
      allOrders.where((o) => _matchesPeriod(o, _periodFilter)).length;

  DashboardPeriodStats get currentPeriodStats {
    if (_periodFilter == 'all' && _account.totalDeliveries > 0) {
      return DashboardPeriodStats(
        deliveriesCount: _account.totalDeliveries,
        totalFees: _account.totalFees,
        totalCollected: _account.totalCollected,
        totalPaidToShop: _account.totalPaidToShop,
      );
    }
    final periodOrders = allOrders.where((o) => _matchesPeriod(o, _periodFilter));
    int delivered = 0;
    double fees = 0;
    double collected = 0;
    for (final o in periodOrders) {
      if (FinancialUtils.isDeliveredStatus(o.status)) {
        delivered++;
        fees += o.deliveryFee;
        collected += o.actualCollected > 0 ? o.actualCollected : FinancialUtils.getOrderDueAmount(o);
      }
    }
    return DashboardPeriodStats(
      deliveriesCount: delivered,
      totalFees: fees,
      totalCollected: collected,
      totalPaidToShop: _account.totalPaidToShop,
    );
  }

  List<DriverOrder> get filteredOrders {
    final list = allOrders.where((order) {
      if (!_matchesPeriod(order, _periodFilter)) return false;
      if (_statusFilter.isEmpty &&
          _displaySettings.hideDeliveredByDefault &&
          FinancialUtils.isDeliveredStatus(order.status)) {
        return false;
      }
      if (!_matchesStatus(order, _statusFilter)) return false;
      return true;
    }).toList();

    list.sort((a, b) {
      final dateA = TextLinkUtils.parseOrderDateTime(a.orderDate)?.millisecondsSinceEpoch ?? 0;
      final dateB = TextLinkUtils.parseOrderDateTime(b.orderDate)?.millisecondsSinceEpoch ?? 0;
      switch (_displaySettings.sortMode) {
        case OrderSortMode.oldest:
          return dateA != dateB ? dateA.compareTo(dateB) : a.id.compareTo(b.id);
        case OrderSortMode.highestDue:
          final dueA = FinancialUtils.getOrderDueAmount(a);
          final dueB = FinancialUtils.getOrderDueAmount(b);
          return dueB != dueA ? dueB.compareTo(dueA) : dateB.compareTo(dateA);
        case OrderSortMode.activeFirst:
          final actA = FinancialUtils.isActivePendingOrder(a) ? 0 : 1;
          final actB = FinancialUtils.isActivePendingOrder(b) ? 0 : 1;
          return actA != actB ? actA.compareTo(actB) : dateB.compareTo(dateA);
        case OrderSortMode.newest:
          return dateB != dateA ? dateB.compareTo(dateA) : b.id.compareTo(a.id);
      }
    });

    return list;
  }

  DriverSummary? summaryFor(String period) => _summaries[period];

  Future<void> bootstrap() async {
    _isBootstrapping = true;
    notifyListeners();

    _themeMode = await cache.loadThemeMode();
    _displaySettings = await cache.loadDisplaySettings();
    final filters = await cache.loadFilters();
    _statusFilter = filters.status;
    _periodFilter = filters.period;
    _preparedMap = await cache.loadPreparedMap();
    _lastCacheSync = await cache.loadLastCacheSync();

    await queue.init();
    _session = await cache.loadSession();

    if (_session != null) {
      apiClient.setAuthToken(_session!.token);
      _orders = await cache.loadOrders();
      _account = await cache.loadAccount();
      _returnRequests = await cache.loadReturns();
      _wallets = await cache.loadWallets();
      _currencies = await cache.loadCurrencies();
      for (final p in ['day', 'last2days', 'week', 'month', 'all']) {
        final s = await cache.loadSummary(p);
        if (s != null) _summaries[p] = s;
      }
      final savedAlertIds = await cache.loadKnownStoreAlertIds();
      _knownStoreAlertIds
        ..clear()
        ..addAll(savedAlertIds);
      if (_orders.isNotEmpty) {
        _knownOrderIds.addAll(_orders.map((o) => o.id));
        _hasInitialOrderSnapshot = true;
      }
    }

    _isBootstrapping = false;
    notifyListeners();

    await apiClient.init();
    _startConnectivityWatcher();

    if (isLoggedIn) {
      _startPolling();
      unawaited(_runPostStartupSync());
    }
  }

  Future<void> _runPostStartupSync() async {
    if (apiClient.activeRoute == ActiveRoute.offline) {
      await apiClient.checkConnection();
    }
    if (apiClient.activeRoute == ActiveRoute.offline) return;
    await _verifySessionSilently();
    if (!isLoggedIn) return;
    if (queue.hasActionableOperations) {
      await queue.syncAllFifo();
    }
    await Future.wait([
      refreshOrders(silent: _orders.isNotEmpty),
      refreshMeta(),
      refreshReturnRequests(silent: true),
      registerFcmToken(),
    ]);
  }

  void _startConnectivityWatcher() {
    _connectivitySub?.cancel();
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) async {
      final hasAny = results.any((r) => r != ConnectivityResult.none);
      if (!hasAny) {
        await apiClient.checkConnection();
        return;
      }
      final route = await apiClient.checkConnection(forceAutoLanScan: true);
      if (route != ActiveRoute.offline && isLoggedIn) {
        if (queue.hasActionableOperations) {
          await queue.syncAllFifo();
        }
        await refreshOrders(silent: true);
      }
    });
  }

  void onAppPaused() {
    _pollingTimer?.cancel();
    _pollingTimer = null;
    _activePollingInterval = null;
  }

  Future<void> onAppResumed() async {
    if (!isLoggedIn) return;
    _startPolling();
    final route = await apiClient.checkConnection();
    if (route != ActiveRoute.offline) {
      if (queue.hasActionableOperations) {
        await queue.syncAllFifo(bypassCircuit: true);
      }
      await refreshOrders(silent: true, bypassCircuit: true);
    }
  }

  void _startPolling() {
    final interval = _desiredPollingInterval;
    _pollingTimer?.cancel();
    _activePollingInterval = interval;
    _pollingTimer = Timer.periodic(interval, (_) async {
      if (!isLoggedIn) return;
      if (apiClient.activeRoute == ActiveRoute.offline) {
        await apiClient.checkConnection();
      } else if (apiClient.activeRoute == ActiveRoute.tunnel) {
        await apiClient.trySilentLanRecovery();
      }
      if (apiClient.activeRoute == ActiveRoute.offline) return;
      if (queue.hasActionableOperations) {
        await queue.syncAllFifo();
      }
      await _silentPollForNewOrders();
    });
  }

  List<StorePendingAlert> _parseStorePendingAlerts(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => StorePendingAlert.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> _updateStorePendingAlerts(dynamic raw) async {
    final incoming = _parseStorePendingAlerts(raw);
    final newAlerts = incoming
        .where((a) => !_knownStoreAlertIds.contains(a.storeOrderId))
        .toList();

    _storePendingAlerts = incoming;
    _knownStoreAlertIds
      ..clear()
      ..addAll(incoming.map((a) => a.storeOrderId));
    await cache.saveKnownStoreAlertIds(_knownStoreAlertIds);

    if (newAlerts.isNotEmpty && _displaySettings.enableOrderNotifications) {
      await NotificationService.notifyStorePendingAlerts(newAlerts);
    }
  }

  Future<void> _silentPollForNewOrders() async {
    if (_session == null) return;
    try {
      final isTunnelLite = apiClient.activeRoute == ActiveRoute.tunnel &&
          _periodFilter != 'all' &&
          _periodFilter != 'month';
      final data = await apiClient.get(
        '/driver/orders',
        queryParams: {
          'driver_id': _session!.id.toString(),
          'page': '1',
          'limit': isTunnelLite ? '80' : '200',
          'period': isTunnelLite ? 'last2days' : 'all',
        },
      );
      if (data is! Map) return;
      final incomingOrders = _parseOrdersList(data['orders']);
      final incomingAccount = data['account'] is Map
          ? DriverAccount.fromJson(Map<String, dynamic>.from(data['account']))
          : _account;

      List<DriverOrder> mergedOrders = incomingOrders;
      if (isTunnelLite && _orders.isNotEmpty) {
        final incomingIds = incomingOrders.map((o) => o.id).toSet();
        final cutoff = DateTime.now().subtract(const Duration(days: 2));
        final preservedOlder = _orders.where((o) {
          if (incomingIds.contains(o.id)) return false;
          final dt = TextLinkUtils.parseOrderDateTime(o.orderDate);
          return dt != null && dt.isBefore(cutoff);
        }).toList();
        mergedOrders = [...incomingOrders, ...preservedOlder];
      }

      await _detectAndNotifyChanges(mergedOrders);
      await _updateStorePendingAlerts(data['store_pending_alerts']);
      _orders = mergedOrders;
      _account = incomingAccount;
      _knownOrderIds
        ..clear()
        ..addAll(_orders.map((o) => o.id));
      _hasInitialOrderSnapshot = true;
      _lastCacheSync = DateTime.now();

      await cache.saveOrders(_orders);
      await cache.saveAccount(_account);
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _detectAndNotifyChanges(List<DriverOrder> incomingOrders) async {
    if (!_hasInitialOrderSnapshot || _orders.isEmpty) return;

    final detected = OrderDiffService.detectChanges(
      previous: _orders,
      incoming: incomingOrders,
    );
    if (detected.isEmpty) return;

    final newAlerts = detected.where((a) => a.isNewOrder).toList();
    final modAlerts = detected.where((a) => !a.isNewOrder).toList();

    if (_displaySettings.enableOrderNotifications) {
      if (newAlerts.isNotEmpty) {
        await NotificationService.notifyNewOrders(
          count: newAlerts.length,
          firstCustomer: newAlerts.first.customerName,
          firstOrderId: newAlerts.first.orderId,
        );
      }

      for (final mod in modAlerts) {
        await NotificationService.notifyOrderModified(
          orderId: mod.orderId,
          customerName: mod.customerName,
          summaryLines: mod.changes.map((c) => c.shortSummary).toList(),
        );
      }
    }

    if (_displaySettings.enableOrderChangePopup) {
      for (final alert in detected) {
        final alreadyQueued = _pendingAlerts.any(
          (e) => e.orderId == alert.orderId && e.isNewOrder == alert.isNewOrder,
        );
        if (!alreadyQueued) {
          _pendingAlerts.add(alert);
        }
      }
    }
  }

  Future<void> registerFcmToken() async {
    if (_session == null || apiClient.activeRoute == ActiveRoute.offline) return;
    await FcmService.registerTokenWithServer(
      apiClient: apiClient,
      driverId: _session!.id,
    );
  }

  Future<void> handleIncomingPushMessage({String? title, String? body}) async {
    if (!isLoggedIn) return;
    if (_displaySettings.enableOrderNotifications &&
        ((title != null && title.trim().isNotEmpty) || (body != null && body.trim().isNotEmpty))) {
      await NotificationService.showRemoteNotification(
        title: (title != null && title.trim().isNotEmpty) ? title.trim() : 'تحديث جديد من لمسات منزلية',
        body: (body != null && body.trim().isNotEmpty) ? body.trim() : 'اضغط لمراجعة الطلبات',
      );
    }
    await refreshOrders(silent: true);
  }

  Future<void> _verifySessionSilently() async {
    try {
      final res = await apiClient.get('/auth/me');
      if (res is Map && res['user'] is Map) {
        final u = Map<String, dynamic>.from(res['user']);
        _session = UserSession(
          token: _session!.token,
          id: parseInt(u['id'], _session!.id),
          username: (u['username'] ?? _session!.username).toString(),
          name: (u['name'] ?? u['username'] ?? _session!.name).toString(),
          role: (u['role'] ?? _session!.role).toString(),
        );
        await cache.saveSession(_session!);
        notifyListeners();
      }
    } on ApiException catch (e) {
      if (e.statusCode == 401 && !queue.hasPendingOperations) {
        await logout(force: true);
      }
    } catch (_) {}
  }

  Future<ActionResult> login({
    required String username,
    required String password,
    String? customServerUrl,
  }) async {
    if (customServerUrl != null && customServerUrl.trim().isNotEmpty) {
      await apiClient.applyLoginServerUrl(customServerUrl);
    } else {
      await apiClient.checkConnection();
    }

    try {
      final res = await apiClient.post('/auth/login', {
        'username': username.trim(),
        'password': password,
      });

      if (res is! Map || (res['token'] ?? '').toString().isEmpty) {
        return const ActionResult(
          success: false,
          message: 'استجابة غير صالحة من السيرفر أثناء تسجيل الدخول',
        );
      }

      final userMap = res['user'] is Map ? Map<String, dynamic>.from(res['user']) : <String, dynamic>{};
      final session = UserSession(
        token: res['token'].toString(),
        id: parseInt(userMap['id'] ?? res['driver_id']),
        username: (userMap['username'] ?? username.trim()).toString(),
        name: (userMap['name'] ?? userMap['username'] ?? username.trim()).toString(),
        role: (userMap['role'] ?? 'driver').toString(),
      );

      _session = session;
      apiClient.setAuthToken(session.token);
      await cache.saveSession(session);
      _hasInitialOrderSnapshot = false;
      _knownOrderIds.clear();
      notifyListeners();

      _startPolling();
      await Future.wait([
        refreshOrders(silent: true),
        refreshMeta(),
        refreshReturnRequests(silent: true),
        registerFcmToken(),
      ]);

      return const ActionResult(success: true, message: 'تم تسجيل الدخول بنجاح');
    } on ApiException catch (e) {
      return ActionResult(success: false, message: e.message);
    } catch (e) {
      return ActionResult(success: false, message: 'تعذر تسجيل الدخول: $e');
    }
  }

  Future<bool> logout({bool force = false}) async {
    if (!force && queue.hasPendingOperations) {
      return false;
    }
    _pollingTimer?.cancel();
    _session = null;
    _orders = [];
    _account = const DriverAccount();
    _returnRequests = [];
    _summaries.clear();
    _knownOrderIds.clear();
    _storePendingAlerts = [];
    _knownStoreAlertIds.clear();
    _hasInitialOrderSnapshot = false;
    apiClient.setAuthToken(null);
    await cache.clearSession();
    notifyListeners();
    return true;
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await cache.saveThemeMode(mode);
    notifyListeners();
  }

  Future<void> updateDisplaySettings(DisplaySettings updated) async {
    _displaySettings = updated;
    await cache.saveDisplaySettings(updated);
    notifyListeners();
  }

  Future<void> resetDisplaySettings() async {
    _displaySettings = const DisplaySettings();
    await cache.saveDisplaySettings(_displaySettings);
    notifyListeners();
  }

  Future<void> setFilters({String? status, String? period}) async {
    if (status != null) _statusFilter = status;
    if (period != null) _periodFilter = period;
    await cache.saveFilters(status: _statusFilter, period: _periodFilter);
    notifyListeners();
  }

  Future<void> resetFilters() async {
    _statusFilter = '';
    _periodFilter = 'all';
    await cache.saveFilters(status: '', period: 'all');
    notifyListeners();
  }

  Future<void> refreshOrders({bool silent = false, bool bypassCircuit = false}) async {
    if (_session == null) return;
    if (!silent) {
      _isLoadingOrders = true;
      _lastError = null;
      notifyListeners();
    }

    try {
      final shouldBypass = bypassCircuit || !silent;
      if (queue.hasActionableOperations && apiClient.activeRoute != ActiveRoute.offline) {
        await queue.syncAllFifo(bypassCircuit: shouldBypass);
      }
      final data = await apiClient.get(
        '/driver/orders',
        queryParams: {
          'driver_id': _session!.id.toString(),
          'page': '1',
          'limit': '300',
          'period': 'all',
        },
        bypassCircuit: shouldBypass,
      );
      if (data is Map) {
        final incomingOrders = _parseOrdersList(data['orders']);
        await _detectAndNotifyChanges(incomingOrders);
        await _updateStorePendingAlerts(data['store_pending_alerts']);
        _orders = incomingOrders;
        if (data['account'] is Map) {
          _account = DriverAccount.fromJson(Map<String, dynamic>.from(data['account']));
        }
        _knownOrderIds
          ..clear()
          ..addAll(_orders.map((o) => o.id));
        _hasInitialOrderSnapshot = true;
        _lastCacheSync = DateTime.now();

        await cache.saveOrders(_orders);
        await cache.saveAccount(_account);
      }
    } on ApiException catch (e) {
      if (!silent) _lastError = e.message;
    } catch (e) {
      if (!silent) _lastError = e.toString();
    } finally {
      _isLoadingOrders = false;
      notifyListeners();
    }
  }

  DriverOrder? findOrderById(int orderId) {
    for (final o in allOrders) {
      if (o.id == orderId) return o;
    }
    return null;
  }

  Future<List<OrderItem>> refreshOrderItems(int orderId) async {
    final existing = findOrderById(orderId);
    try {
      final data = await apiClient.get(
        '/driver/order-items',
        queryParams: {'order_id': orderId.toString()},
      );
      if (data is Map && data['items'] is List) {
        final items = (data['items'] as List)
            .whereType<Map>()
            .map((e) => OrderItem.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        final idx = _orders.indexWhere((o) => o.id == orderId);
        if (idx != -1) {
          _orders[idx] = _orders[idx].copyWith(items: items);
          await cache.saveOrders(_orders);
          notifyListeners();
        }
        return items;
      }
    } catch (_) {}
    return existing?.items ?? [];
  }

  Future<void> refreshMeta() async {
    try {
      final results = await Future.wait([
        apiClient.get('/wallets').catchError((_) => null),
        apiClient.get('/currencies').catchError((_) => null),
      ]);

      final wData = results[0];
      if (wData is List) {
        _wallets = wData
            .whereType<Map>()
            .map((e) => WalletModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        await cache.saveWallets(_wallets);
      } else if (wData is Map && wData['wallets'] is List) {
        _wallets = (wData['wallets'] as List)
            .whereType<Map>()
            .map((e) => WalletModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        await cache.saveWallets(_wallets);
      }

      final cData = results[1];
      if (cData is List) {
        final parsed = cData
            .whereType<Map>()
            .map((e) => CurrencyModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (parsed.isNotEmpty) {
          _currencies = parsed;
          await cache.saveCurrencies(_currencies);
        }
      } else if (cData is Map && cData['currencies'] is List) {
        final parsed = (cData['currencies'] as List)
            .whereType<Map>()
            .map((e) => CurrencyModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        if (parsed.isNotEmpty) {
          _currencies = parsed;
          await cache.saveCurrencies(_currencies);
        }
      }

      notifyListeners();
    } catch (_) {}
  }

  Future<void> refreshReturnRequests({bool silent = false}) async {
    if (_session == null) return;
    if (!silent) {
      _isLoadingReturns = true;
      notifyListeners();
    }
    try {
      final data = await apiClient.get(
        '/driver/return-requests',
        queryParams: {'driver_id': _session!.id.toString()},
      );
      if (data is Map && data['return_requests'] is List) {
        _returnRequests = (data['return_requests'] as List)
            .whereType<Map>()
            .map((e) => ReturnRequest.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        await cache.saveReturns(_returnRequests);
      }
    } catch (_) {
    } finally {
      _isLoadingReturns = false;
      notifyListeners();
    }
  }

  Future<DriverSummary?> fetchSummary(String period) async {
    if (_session == null) return null;
    _isLoadingSummary = true;
    notifyListeners();
    try {
      final apiPeriod = period == 'today' ? 'day' : period;
      final data = await apiClient.get(
        '/driver/summary',
        queryParams: {
          'driver_id': _session!.id.toString(),
          'period': apiPeriod,
        },
      );
      if (data is Map) {
        final summary = DriverSummary.fromJson(Map<String, dynamic>.from(data));
        _summaries[apiPeriod] = summary;
        await cache.saveSummary(apiPeriod, summary);
        return summary;
      }
    } catch (_) {
      return _summaries[period == 'today' ? 'day' : period];
    } finally {
      _isLoadingSummary = false;
      notifyListeners();
    }
    return _summaries[period == 'today' ? 'day' : period];
  }

  double _rateForCurrencyId(int? currencyId) {
    if (currencyId == null) return baseCurrency.rateToBase;
    for (final c in currencies) {
      if (c.id == currencyId) return c.rateToBase > 0 ? c.rateToBase : 1.0;
    }
    return baseCurrency.rateToBase;
  }

  Future<void> _refreshActiveSummariesInBackground() async {
    final periods = _summaries.keys.isEmpty ? ['day', 'week'] : _summaries.keys.toList();
    for (final p in periods) {
      unawaited(fetchSummary(p));
    }
  }

  Future<ActionResult> submitDeliveryUpdate({
    required DriverOrder order,
    required String deliveryStatus,
    String? paymentMethod,
    double cashCollected = 0,
    double walletCollected = 0,
    int? walletId,
    int? cashCurrencyId,
    int? walletCurrencyId,
    String notes = '',
  }) async {
    if (_submittingOrderIds.contains(order.id)) {
      return const ActionResult(
        success: false,
        message: 'جاري معالجة هذا الطلب بالفعل...',
      );
    }

    final latestOrder = findOrderById(order.id) ?? order;
    if (FinancialUtils.isFinalStatus(latestOrder.status)) {
      return const ActionResult(
        success: false,
        message: 'هذا الطلب منتهٍ بالفعل ولا يمكن تعديله',
      );
    }

    _submittingOrderIds.add(order.id);

    final opId = OfflineQueueService.generateOperationId('del');
    final isDelivered = deliveryStatus == 'تم التوصيل';
    final effectiveCashCurrencyId = cashCurrencyId ?? baseCurrency.id;
    final payload = <String, dynamic>{
      'order_id': order.id,
      'delivery_status': deliveryStatus,
      'notes': notes.trim(),
      'operation_id': opId,
    };

    if (isDelivered) {
      payload['payment_method'] = paymentMethod ?? 'نقدي';
      payload['cash_collected'] = cashCollected;
      payload['wallet_collected'] = walletCollected;
      payload['wallet_id'] = walletId;
      payload['cash_currency_id'] = effectiveCashCurrencyId;
      payload['wallet_currency_id'] = walletCurrencyId ?? baseCurrency.id;
    }

    // Snapshot before optimistic update so we can roll back cleanly on server rejection
    final prevAccount = _account;
    final orderIdx = _orders.indexWhere((o) => o.id == order.id);
    final prevOrder = orderIdx != -1 ? _orders[orderIdx] : null;

    // Instant optimistic UI & balance update (matches server: balance += cashBase - deliveryFee)
    final cashBase = isDelivered ? cashCollected * _rateForCurrencyId(effectiveCashCurrencyId) : 0.0;
    final feeBase = isDelivered ? latestOrder.deliveryFee : 0.0;
    if (orderIdx != -1) {
      _orders[orderIdx] = _orders[orderIdx].copyWith(
        status: isDelivered ? 'تم التسليم' : deliveryStatus,
        deliveryNotes: notes.trim().isNotEmpty ? notes.trim() : _orders[orderIdx].deliveryNotes,
        actualCollected: isDelivered ? cashBase : _orders[orderIdx].actualCollected,
      );
    }
    if (isDelivered) {
      final balanceDelta = cashBase - feeBase;
      _account = _account.copyWith(
        balance: _account.balance + balanceDelta,
        totalDeliveries: _account.totalDeliveries + 1,
        totalCollected: _account.totalCollected + cashBase,
        totalFees: _account.totalFees + feeBase,
      );
    }
    notifyListeners();
    unawaited(cache.saveOrders(_orders));
    unawaited(cache.saveAccount(_account));

    try {
      if (apiClient.activeRoute == ActiveRoute.offline || queue.hasActionableOperations) {
        await queue.enqueueDeliveryUpdate(payload);
        notifyListeners();
        return const ActionResult(
          success: true,
          queuedOffline: true,
          message: 'تم تحديث الرصيد وحفظ العملية محلياً للمزامنة فور عودة الاتصال',
        );
      }

      try {
        await apiClient.post('/driver/update-delivery', payload, operationId: opId);
        await refreshOrders(silent: true);
        unawaited(_refreshActiveSummariesInBackground());
        return const ActionResult(
          success: true,
          message: 'تم تحديث حالة التوصيل والرصيد بنجاح',
        );
      } on ApiException catch (e) {
        if (e.isNetworkError) {
          await queue.enqueueDeliveryUpdate(payload);
          notifyListeners();
          return ActionResult(
            success: true,
            queuedOffline: true,
            message: e.isTimeout
                ? 'انتهت المهلة — تم حفظ العملية في طابور المزامنة الآمن لمنع التكرار'
                : 'انقطع الاتصال — تم تحديث الرصيد وحفظ التحديث محلياً للمزامنة التلقائية',
          );
        }
        // Roll back optimistic state on explicit server rejection (4xx/409)
        if (orderIdx != -1 && prevOrder != null && orderIdx < _orders.length) {
          _orders[orderIdx] = prevOrder;
        }
        _account = prevAccount;
        await cache.saveOrders(_orders);
        await cache.saveAccount(_account);
        notifyListeners();
        return ActionResult(success: false, message: e.message);
      } catch (_) {
        await queue.enqueueDeliveryUpdate(payload);
        notifyListeners();
        return const ActionResult(
          success: true,
          queuedOffline: true,
          message: 'تم حفظ التحديث في طابور المزامنة المحلي',
        );
      }
    } finally {
      _submittingOrderIds.remove(order.id);
      notifyListeners();
    }
  }

  Future<ActionResult> addDriverNote({
    required DriverOrder order,
    required String note,
  }) async {
    final cleanNote = note.trim();
    if (cleanNote.isEmpty) {
      return const ActionResult(success: false, message: 'يرجى كتابة الملاحظة');
    }

    // Optimistic local save so driver sees it immediately
    final idx = _orders.indexWhere((o) => o.id == order.id);
    if (idx != -1) {
      _orders[idx] = _orders[idx].copyWith(deliveryNotes: cleanNote);
      await cache.saveOrders(_orders);
      notifyListeners();
    }

    final opId = OfflineQueueService.generateOperationId('note');
    final payload = {
      'order_id': order.id,
      'note': cleanNote,
      'operation_id': opId,
    };

    if (apiClient.activeRoute == ActiveRoute.offline) {
      await queue.enqueueAddNote(order.id, cleanNote, operationId: opId);
      notifyListeners();
      return const ActionResult(
        success: true,
        queuedOffline: true,
        message: 'تم حفظ الملاحظة محلياً وستُرسل للإدارة فور عودة الاتصال',
      );
    }

    try {
      await apiClient.post('/driver/add-note', payload, operationId: opId);
      await refreshOrders(silent: true);
      return const ActionResult(
        success: true,
        message: 'تم حفظ وإرسال الملاحظة للإدارة بنجاح',
      );
    } on ApiException catch (e) {
      if (e.statusCode == 404) {
        return const ActionResult(
          success: true,
          queuedOffline: true,
          message: 'تم حفظ الملاحظة محلياً (أضف مسار /driver/add-note في السيرفر لمزامنتها للمدير)',
        );
      }
      if (e.isNetworkError) {
        await queue.enqueueAddNote(order.id, cleanNote, operationId: opId);
        notifyListeners();
        return const ActionResult(
          success: true,
          queuedOffline: true,
          message: 'تم حفظ الملاحظة في طابور المزامنة المحلي',
        );
      }
      return ActionResult(success: false, message: e.message);
    } catch (_) {
      await queue.enqueueAddNote(order.id, cleanNote, operationId: opId);
      notifyListeners();
      return const ActionResult(
        success: true,
        queuedOffline: true,
        message: 'تم حفظ الملاحظة في طابور المزامنة المحلي',
      );
    }
  }

  Future<ActionResult> confirmReturnRequest(ReturnRequest req) async {
    final opId = OfflineQueueService.generateOperationId('ret');
    final payload = {
      'return_id': req.id,
      'operation_id': opId,
    };

    if (apiClient.activeRoute == ActiveRoute.offline || queue.hasActionableOperations) {
      await queue.enqueueConfirmReturn(req.id, operationId: opId);
      notifyListeners();
      return const ActionResult(
        success: true,
        queuedOffline: true,
        message: 'تم حفظ تأكيد المرتجع محلياً وسيتم إرساله فور عودة الاتصال',
      );
    }

    try {
      await apiClient.post('/driver/confirm-return', payload, operationId: opId);
      await refreshReturnRequests(silent: true);
      await refreshOrders(silent: true);
      return const ActionResult(
        success: true,
        message: 'تم تأكيد استلام المرتجع بنجاح',
      );
    } on ApiException catch (e) {
      if (e.isNetworkError) {
        await queue.enqueueConfirmReturn(req.id, operationId: opId);
        notifyListeners();
        return const ActionResult(
          success: true,
          queuedOffline: true,
          message: 'تم حفظ تأكيد المرتجع في طابور المزامنة المحلي',
        );
      }
      return ActionResult(success: false, message: e.message);
    } catch (_) {
      await queue.enqueueConfirmReturn(req.id, operationId: opId);
      notifyListeners();
      return const ActionResult(
        success: true,
        queuedOffline: true,
        message: 'تم حفظ تأكيد المرتجع في طابور المزامنة المحلي',
      );
    }
  }

  Future<SyncRunResult> triggerManualSync() async {
    await apiClient.checkConnection();
    final res = await queue.syncAllFifo(bypassCircuit: true);
    if (res.syncedCount > 0) {
      await refreshOrders(silent: true, bypassCircuit: true);
      await refreshReturnRequests(silent: true);
    }
    return res;
  }

  Future<SyncRunResult> retryPermanentFailedOperation(String operationId) async {
    await queue.retryPermanentOperation(operationId);
    return await triggerManualSync();
  }

  Future<void> discardFailedOperation(String operationId) async {
    await queue.removeOperation(operationId);
    await refreshOrders(silent: true);
  }

  // ============ Preparation Checklist ============

  Set<String> getPreparedKeys(int orderId) => _preparedMap[orderId] ?? <String>{};

  bool isItemPrepared(int orderId, OrderItem item) {
    return getPreparedKeys(orderId).contains(item.uniquePrepKey);
  }

  int getPreparedCount(DriverOrder order) {
    final set = getPreparedKeys(order.id);
    if (order.items.isEmpty) return set.length;
    return order.items.where((i) => set.contains(i.uniquePrepKey)).length;
  }

  bool isOrderFullyPrepared(DriverOrder order) {
    final s = order.status.trim();
    final prep = (order.prepStatus ?? '').trim().toLowerCase();
    if (prep == 'pending') return false;
    if (s == 'جاهز للتوصيل' || s == 'جاهز' || s == 'ready' || prep == 'ready' || prep == 'تم التجهيز') {
      return true;
    }
    if (order.items.isEmpty) return getPreparedKeys(order.id).isNotEmpty;
    return getPreparedCount(order) >= order.items.length;
  }

  Future<void> togglePreparedItem(int orderId, OrderItem item) async {
    final set = Set<String>.from(_preparedMap[orderId] ?? <String>{});
    if (set.contains(item.uniquePrepKey)) {
      set.remove(item.uniquePrepKey);
    } else {
      set.add(item.uniquePrepKey);
    }
    _preparedMap[orderId] = set;
    await cache.savePreparedMap(_preparedMap);
    notifyListeners();
  }

  Future<void> toggleAllPrepared(DriverOrder order) async {
    if (order.items.isEmpty) return;
    final allPrepared = getPreparedCount(order) >= order.items.length;
    if (allPrepared) {
      _preparedMap.remove(order.id);
    } else {
      _preparedMap[order.id] = order.items.map((e) => e.uniquePrepKey).toSet();
    }
    await cache.savePreparedMap(_preparedMap);
    notifyListeners();
  }

  Future<void> clearAllPreparedItems() async {
    _preparedMap.clear();
    await cache.savePreparedMap(_preparedMap);
    notifyListeners();
  }

  // ============ Filtering Helpers ============

  List<DriverOrder> _parseOrdersList(dynamic raw) {
    if (raw is! List) return [];
    return raw
        .whereType<Map>()
        .map((e) => DriverOrder.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  bool _matchesStatus(DriverOrder order, String filter) {
    if (filter.isEmpty) return true;
    if (filter == 'جاهز للتوصيل' || filter == 'جاهز') {
      return order.status == 'جاهز للتوصيل' ||
          order.status == 'جاهز' ||
          isOrderFullyPrepared(order);
    }
    return order.status == filter;
  }

  bool _matchesPeriod(DriverOrder order, String period) {
    if (period.isEmpty || period == 'all') return true;
    final local = TextLinkUtils.parseOrderDateTime(order.orderDate);
    if (local == null) return true;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);

    switch (period) {
      case 'today':
      case 'day':
        return !local.isBefore(todayStart);
      case 'last2days':
        return !local.isBefore(todayStart.subtract(const Duration(days: 2)));
      case 'week':
        return !local.isBefore(todayStart.subtract(const Duration(days: 7)));
      case 'month':
        return !local.isBefore(todayStart.subtract(const Duration(days: 30)));
      default:
        return true;
    }
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _connectivitySub?.cancel();
    apiClient.removeListener(_onChildChanged);
    queue.removeListener(_onChildChanged);
    super.dispose();
  }
}
