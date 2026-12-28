import 'package:flutter/material.dart';
import '../models/connection_models.dart';
import '../services/driver_controller.dart';
import '../utils/text_link_utils.dart';
import 'connection_settings_sheet.dart';
import 'display_settings_screen.dart';
import 'orders_screen.dart';
import 'profile_screen.dart';
import 'returns_screen.dart';
import 'search_screen.dart';
import '../widgets/order_change_dialog.dart';
import 'stats_screen.dart';

class HomeShell extends StatefulWidget {
  final DriverController controller;

  const HomeShell({super.key, required this.controller});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _selectedIndex = 0;
  bool _isShowingChangeDialog = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.addListener(_onControllerUpdated);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.controller.refreshOrders(silent: widget.controller.allOrders.isNotEmpty);
      _maybeShowWelcome();
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerUpdated);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onControllerUpdated() {
    if (!mounted || _isShowingChangeDialog) return;
    if (widget.controller.hasPendingAlerts) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _drainAlerts());
    }
  }

  Future<void> _drainAlerts() async {
    if (!mounted || _isShowingChangeDialog) return;
    _isShowingChangeDialog = true;
    try {
      while (mounted && widget.controller.hasPendingAlerts) {
        final next = widget.controller.consumeNextAlert();
        if (next == null) break;
        await OrderChangeDialog.show(
          context,
          controller: widget.controller,
          alert: next,
        );
      }
    } finally {
      _isShowingChangeDialog = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.controller.isLoggedIn) return;
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      widget.controller.onAppPaused();
    } else if (state == AppLifecycleState.resumed) {
      widget.controller.onAppResumed();
    }
  }

  Future<void> _maybeShowWelcome() async {
    final shouldShow = await widget.controller.cache.shouldShowWelcomeToday();
    if (!shouldShow || !mounted) return;
    await widget.controller.cache.markWelcomeShownToday();
    if (!mounted) return;

    final name = widget.controller.session?.displayName ?? 'المندوب';
    final activeCount = widget.controller.activePendingOrdersCount;
    final tip = TextLinkUtils.randomDriverTip();

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.waving_hand_rounded, color: Theme.of(ctx).colorScheme.primary),
            const SizedBox(width: 8),
            Expanded(child: Text('أهلاً بك يا $name')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'لديك حالياً $activeCount طلب نشط بانتظار التوصيل.',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(ctx).colorScheme.secondaryContainer.withAlpha(110),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text('💡 نصيحة اليوم: $tip'),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('استعراض الطلبات'),
          ),
        ],
      ),
    );
  }

  String _titleForIndex(int index) {
    switch (index) {
      case 0:
        return 'طلباتي';
      case 1:
        return 'البحث السريع';
      case 2:
        return 'طلبات المرتجعات';
      case 3:
        return 'الإحصائيات';
      case 4:
        return 'حسابي';
      default:
        return 'مندوبي - لمسات منزلية';
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.controller.apiClient;
    final route = api.activeRoute;
    final pendingSync = widget.controller.queue.pendingCount;
    final pendingReturns = widget.controller.pendingReturnsCount;

    final routeColor = route == ActiveRoute.lan
        ? const Color(0xFF16A34A)
        : route == ActiveRoute.tunnel
            ? const Color(0xFF2563EB)
            : const Color(0xFFDC2626);

    final pages = [
      OrdersScreen(controller: widget.controller),
      SearchScreen(controller: widget.controller),
      ReturnsScreen(controller: widget.controller),
      StatsScreen(controller: widget.controller),
      ProfileScreen(controller: widget.controller),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _titleForIndex(_selectedIndex),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            tooltip: 'تخصيص العرض',
            onPressed: () => DisplaySettingsScreen.open(context, widget.controller),
            icon: const Icon(Icons.tune_rounded),
          ),
          if (pendingSync > 0)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 6),
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () async {
                  final res = await widget.controller.triggerManualSync();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        res.syncedCount > 0
                            ? 'تمت مزامنة ${res.syncedCount} عملية بنجاح'
                            : 'بانتظار توفر الاتصال لمزامنة $pendingSync عملية',
                      ),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD97706).withAlpha(28),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0xFFD97706).withAlpha(110)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.sync_rounded, size: 15, color: Color(0xFFD97706)),
                      const SizedBox(width: 4),
                      Text(
                        '$pendingSync',
                        style: const TextStyle(
                          color: Color(0xFFD97706),
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 12),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => ConnectionSettingsSheet.show(context, api),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: routeColor.withAlpha(24),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: routeColor.withAlpha(90)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (api.isProbing)
                      SizedBox(
                        width: 10,
                        height: 10,
                        child: CircularProgressIndicator(strokeWidth: 1.8, color: routeColor),
                      )
                    else
                      Icon(Icons.circle, size: 9, color: routeColor),
                    const SizedBox(width: 6),
                    Text(
                      route.arabicLabel,
                      style: TextStyle(
                        color: routeColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: pages,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (i) => setState(() => _selectedIndex = i),
        destinations: [
          NavigationDestination(
            icon: Badge(
              isLabelVisible: widget.controller.storePendingAlerts.isNotEmpty,
              backgroundColor: const Color(0xFFEA580C),
              label: Text('${widget.controller.storePendingAlerts.length}'),
              child: const Icon(Icons.local_shipping_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: widget.controller.storePendingAlerts.isNotEmpty,
              backgroundColor: const Color(0xFFEA580C),
              label: Text('${widget.controller.storePendingAlerts.length}'),
              child: const Icon(Icons.local_shipping_rounded),
            ),
            label: 'الطلبات',
          ),
          const NavigationDestination(
            icon: Icon(Icons.search_rounded),
            selectedIcon: Icon(Icons.search_rounded),
            label: 'بحث',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: pendingReturns > 0,
              label: Text('$pendingReturns'),
              child: const Icon(Icons.assignment_return_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: pendingReturns > 0,
              label: Text('$pendingReturns'),
              child: const Icon(Icons.assignment_return_rounded),
            ),
            label: 'المرتجعات',
          ),
          const NavigationDestination(
            icon: Icon(Icons.bar_chart_outlined),
            selectedIcon: Icon(Icons.bar_chart_rounded),
            label: 'الإحصائيات',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'حسابي',
          ),
        ],
      ),
    );
  }
}
