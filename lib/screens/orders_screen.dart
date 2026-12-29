import 'package:flutter/material.dart';
import '../widgets/order_images_strip.dart';
import '../models/display_settings.dart';
import '../models/driver_models.dart';
import '../services/driver_controller.dart';
import '../utils/delivery_time_utils.dart';
import '../utils/financial_utils.dart';
import '../widgets/delivery_time_badge.dart';
import '../widgets/item_variant_badge.dart';
import '../utils/text_link_utils.dart';
import 'add_note_sheet.dart';
import 'delivery_update_sheet.dart';
import 'display_settings_screen.dart';
import 'invoice_detail_sheet.dart';
import 'route_map_screen.dart';
import 'swipe_cards_screen.dart';

class OrdersScreen extends StatelessWidget {
  final DriverController controller;

  const OrdersScreen({super.key, required this.controller});

  static const List<({String value, String label})> _statusOptions = [
    (value: '', label: 'الكل'),
    (value: 'جديد', label: 'جديد'),
    (value: 'مُسند لمندوب', label: 'مُسند لمندوب'),
    (value: 'جاهز للتوصيل', label: 'جاهز للتوصيل'),
    (value: 'تم التسليم', label: 'تم التسليم'),
    (value: 'فشل التسليم', label: 'فشل التسليم'),
    (value: 'مرتجع جزئي', label: 'مرتجع جزئي'),
    (value: 'مرتجع كلي', label: 'مرتجع كلي'),
    (value: 'ملغي', label: 'ملغي'),
  ];

  static const List<({String value, String label})> _periodOptions = [
    (value: 'all', label: 'كل الفترات'),
    (value: 'today', label: 'اليوم'),
    (value: 'last2days', label: 'آخر يومين'),
    (value: 'week', label: 'آخر 7 أيام'),
    (value: 'month', label: 'آخر 30 يوم'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settings = controller.displaySettings;
    final orders = controller.filteredOrders;
    final account = controller.account;
    final stats = controller.currentPeriodStats;
    final periodLabel = TextLinkUtils.periodArabicLabel(controller.periodFilter);

    return RefreshIndicator(
      onRefresh: () => controller.refreshOrders(),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (settings.showBalanceCard) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            theme.colorScheme.primary,
                            Color.lerp(theme.colorScheme.primary, const Color(0xFF0F172A), 0.45)!,
                          ],
                          begin: AlignmentDirectional.topStart,
                          end: AlignmentDirectional.bottomEnd,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: theme.colorScheme.primary.withAlpha(65),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.account_balance_wallet_rounded, color: Colors.white70, size: 18),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  account.balance < 0
                                      ? 'مستحق لك عند المحل'
                                      : 'المبلغ المستحق عليك للمحل',
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: account.balance < 0
                                      ? const Color(0xFF22C55E).withAlpha(65)
                                      : Colors.white.withAlpha(35),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  account.balance < 0 ? 'رصيد لك' : 'إجمالي كلي',
                                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(
                              FinancialUtils.formatAmount(account.balance.abs()),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              if (settings.showRouteMapButton) ...[
                                Expanded(
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: Colors.white.withAlpha(42),
                                      foregroundColor: Colors.white,
                                      minimumSize: const Size(0, 40),
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
                                    ),
                                    onPressed: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => RouteMapScreen(controller: controller),
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.route_rounded, size: 18),
                                    label: const Text(
                                      'مسار اليوم',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Expanded(
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: Colors.white,
                                    foregroundColor: theme.colorScheme.primary,
                                    minimumSize: const Size(0, 40),
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                  ),
                                  onPressed: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => SwipeCardsScreen(controller: controller),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.style_rounded, size: 18),
                                  label: Text(
                                    'البطاقات (${controller.activePendingOrdersCount})',
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'آخر تسوية: ${account.lastSettlementDate != null && account.lastSettlementDate!.isNotEmpty ? TextLinkUtils.formatOrderDate(account.lastSettlementDate) : '--'}',
                                style: const TextStyle(color: Colors.white70, fontSize: 11),
                              ),
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => DisplaySettingsScreen.open(context, controller),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.tune_rounded, size: 14, color: Colors.white),
                                      SizedBox(width: 4),
                                      Text(
                                        'تخصيص العرض',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  if (settings.showDashboardStatsGrid) ...[
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: 2.15,
                      children: [
                        _MiniStatTile(
                          icon: Icons.local_shipping_rounded,
                          color: const Color(0xFF2563EB),
                          label: 'إجمالي الطلبات ($periodLabel)',
                          value: '${controller.currentPeriodTotalOrdersCount} (موصل ${stats.deliveriesCount})',
                        ),
                        _MiniStatTile(
                          icon: Icons.monetization_on_outlined,
                          color: const Color(0xFF16A34A),
                          label: 'رسوم التوصيل ($periodLabel)',
                          value: FinancialUtils.formatAmount(stats.totalFees),
                        ),
                        _MiniStatTile(
                          icon: Icons.payments_outlined,
                          color: const Color(0xFF4F46E5),
                          label: 'المبالغ المحصلة ($periodLabel)',
                          value: FinancialUtils.formatAmount(stats.totalCollected),
                        ),
                        _MiniStatTile(
                          icon: Icons.account_balance_outlined,
                          color: const Color(0xFFD97706),
                          label: 'المدفوع للمحل',
                          value: FinancialUtils.formatAmount(stats.totalPaidToShop),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],

                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: controller.periodFilter,
                          isDense: true,
                          decoration: const InputDecoration(
                            labelText: 'الفترة الزمنية',
                            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                          ),
                          items: _periodOptions
                              .map((p) => DropdownMenuItem(value: p.value, child: Text(p.label)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) controller.setFilters(period: v);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      PopupMenuButton<OrderSortMode>(
                        tooltip: 'ترتيب الطلبات',
                        initialValue: settings.sortMode,
                        onSelected: (mode) => controller.updateDisplaySettings(
                          settings.copyWith(sortMode: mode),
                        ),
                        itemBuilder: (_) => const [
                          PopupMenuItem(value: OrderSortMode.newest, child: Text('الأحدث أولاً')),
                          PopupMenuItem(value: OrderSortMode.oldest, child: Text('الأقدم أولاً')),
                          PopupMenuItem(value: OrderSortMode.activeFirst, child: Text('النشطة أولاً')),
                          PopupMenuItem(value: OrderSortMode.highestDue, child: Text('الأعلى مبلغاً')),
                        ],
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: theme.cardTheme.color,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: theme.colorScheme.outlineVariant),
                          ),
                          child: const Row(
                            children: [
                              Icon(Icons.sort_rounded, size: 18),
                              SizedBox(width: 4),
                              Text('فرز', style: TextStyle(fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      ),
                      if (controller.statusFilter.isNotEmpty || controller.periodFilter != 'all') ...[
                        const SizedBox(width: 6),
                        IconButton.filledTonal(
                          tooltip: 'إعادة تعيين الفلاتر',
                          onPressed: controller.resetFilters,
                          icon: const Icon(Icons.filter_alt_off_rounded, size: 20),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),

                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _statusOptions.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (context, idx) {
                        final opt = _statusOptions[idx];
                        final selected = controller.statusFilter == opt.value;
                        return ChoiceChip(
                          label: Text(opt.label),
                          selected: selected,
                          onSelected: (_) => controller.setFilters(status: opt.value),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'الطلبات المعروضة: ${orders.length}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (!settings.showBalanceCard)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => SwipeCardsScreen(controller: controller),
                              ),
                            );
                          },
                          icon: const Icon(Icons.style_rounded, size: 16),
                          label: Text('البطاقات (${controller.activePendingOrdersCount})'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          if (controller.queue.permanentFailures.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
              sliver: SliverToBoxAdapter(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDC2626).withAlpha(20),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFDC2626).withAlpha(110)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '⚠️ يوجد ${controller.queue.permanentFailures.length} عملية مرفوضة من السيرفر (لم توقف بقية المزامنة)',
                        style: const TextStyle(
                          color: Color(0xFFDC2626),
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      ...controller.queue.permanentFailures.map((op) {
                        final targetId = op.payload['order_id'] ?? op.payload['return_id'] ?? '';
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'طلب #$targetId: ${op.lastError ?? 'مرفوض من السيرفر'}',
                                  style: const TextStyle(fontSize: 11.5),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              IconButton(
                                tooltip: 'إعادة المحاولة',
                                visualDensity: VisualDensity.compact,
                                onPressed: () => controller.retryPermanentFailedOperation(op.operationId),
                                icon: const Icon(Icons.refresh_rounded, size: 18, color: Color(0xFF2563EB)),
                              ),
                              IconButton(
                                tooltip: 'حذف العملية',
                                visualDensity: VisualDensity.compact,
                                onPressed: () => controller.discardFailedOperation(op.operationId),
                                icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Color(0xFFDC2626)),
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),

          if (controller.storePendingAlerts.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 10),
              sliver: SliverList.separated(
                itemCount: controller.storePendingAlerts.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  return _StorePendingAlertCard(
                    alert: controller.storePendingAlerts[index],
                  );
                },
              ),
            ),

          if (controller.isLoadingOrders && orders.isEmpty)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (orders.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.inbox_rounded, size: 58, color: theme.colorScheme.outline),
                      const SizedBox(height: 10),
                      Text(
                        'لا توجد طلبات تطابق الفلتر الحالي',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      TextButton.icon(
                        onPressed: () {
                          controller.resetFilters();
                          controller.refreshOrders();
                        },
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('تحديث القائمة'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
              sliver: SliverList.separated(
                itemCount: orders.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  return _RichOrderCard(
                    controller: controller,
                    order: orders[index],
                    settings: settings,
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _MiniStatTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  const _MiniStatTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withAlpha(28),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RichOrderCard extends StatelessWidget {
  final DriverController controller;
  final DriverOrder order;
  final DisplaySettings settings;

  const _RichOrderCard({
    required this.controller,
    required this.order,
    required this.settings,
  });


  Future<void> _openDeliveryAction(BuildContext context, String status) async {
    if (status == 'تم التوصيل' && FinancialUtils.getOrderDueAmount(order) <= 0) {
      final res = await controller.submitDeliveryUpdate(
        order: order,
        deliveryStatus: 'تم التوصيل',
        paymentMethod: 'نقدي',
        cashCollected: 0,
        walletCollected: 0,
        notes: order.deliveryNotes ?? '',
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res.message),
          backgroundColor: res.success
              ? (res.queuedOffline ? const Color(0xFFD97706) : const Color(0xFF16A34A))
              : const Color(0xFFDC2626),
        ),
      );
      return;
    }

    await DeliveryUpdateSheet.show(
      context,
      controller: controller,
      order: order,
      initialStatus: status,
    );
  }

  Widget _buildItemsTable(BuildContext context, List<OrderItem> items, OrderModifications? mods) {
    final theme = Theme.of(context);
    final showCheck = settings.showInlinePrepCheckboxes;
    final showTotal = settings.showItemPrices;

    return Table(
      border: TableBorder.all(
        color: theme.colorScheme.outlineVariant.withAlpha(110),
        borderRadius: BorderRadius.circular(8),
      ),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: {
        0: const FlexColumnWidth(3.2), // اسم الصنف
        1: const FlexColumnWidth(1.1), // العدد
        if (showTotal) 2: const FlexColumnWidth(1.6), // الإجمالي
        (showTotal ? 3 : 2): const FlexColumnWidth(2.0), // الملاحظة
      },
      children: [
        TableRow(
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withAlpha(24),
          ),
          children: [
            const _TblHeader('الصنف'),
            const _TblHeader('العدد'),
            if (showTotal) const _TblHeader('الإجمالي'),
            const _TblHeader('الملاحظة'),
          ],
        ),
        ...items.map((item) {
          final checked = controller.isItemPrepared(order.id, item);
          final itemMod = mods?.matchForItem(item);
          final noteStr = [
            if (item.note != null && item.note!.trim().isNotEmpty) item.note!.trim(),
            if (itemMod != null)
              itemMod.type == 'added'
                  ? 'مضاف'
                  : itemMod.type == 'increased'
                      ? 'زيادة'
                      : 'إنقاص',
          ].join(' • ');

          return TableRow(
            decoration: checked
                ? BoxDecoration(color: const Color(0xFF16A34A).withAlpha(18))
                : null,
            children: [
              InkWell(
                onTap: showCheck ? () => controller.togglePreparedItem(order.id, item) : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  child: Row(
                    children: [
                      if (showCheck)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 4),
                          child: Icon(
                            checked
                                ? Icons.check_box_rounded
                                : Icons.check_box_outline_blank_rounded,
                            size: 16,
                            color: checked ? const Color(0xFF16A34A) : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              item.productName,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                decoration: checked ? TextDecoration.lineThrough : null,
                              ),
                            ),
                            if (item.hasVariantLabel || item.isFullSet) ...[
                              const SizedBox(height: 3),
                              ItemVariantBadge(item: item, compact: true),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Text(
                  FinancialUtils.formatQuantity(item.quantity),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              if (showTotal)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  child: Text(
                    FinancialUtils.formatAmount(item.lineTotal, suffix: ''),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
                child: Text(
                  noteStr.isEmpty ? '-' : noteStr,
                  style: TextStyle(
                    fontSize: 11,
                    color: noteStr.isEmpty ? theme.colorScheme.outline : const Color(0xFFD97706),
                    fontWeight: noteStr.isEmpty ? FontWeight.normal : FontWeight.w600,
                  ),
                ),
              ),
            ],
          );
        }),
      ],
    );
  }

  Widget _buildItemsList(BuildContext context, List<OrderItem> items, OrderModifications? mods) {
    final theme = Theme.of(context);
    return Column(
      children: items.map((item) {
        final checked = controller.isItemPrepared(order.id, item);
        final itemMod = mods?.matchForItem(item);
        return InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: settings.showInlinePrepCheckboxes
              ? () => controller.togglePreparedItem(order.id, item)
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (settings.showInlinePrepCheckboxes)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8, top: 1),
                    child: Icon(
                      checked ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                      size: 20,
                      color: checked ? const Color(0xFF16A34A) : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.productName,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          decoration: checked ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      if (item.hasVariantLabel || item.isFullSet)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: ItemVariantBadge(item: item, compact: true),
                        ),
                      if (item.note != null && item.note!.isNotEmpty)
                        Text(
                          '📌 ${item.note}',
                          style: theme.textTheme.labelSmall?.copyWith(color: const Color(0xFFD97706)),
                        ),
                      if (itemMod != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: _ModTag(
                            itemMod.type == 'added'
                                ? '🆕 مضاف'
                                : itemMod.type == 'increased'
                                    ? '⬆️ زادت الكمية'
                                    : '⬇️ نقصت الكمية',
                            itemMod.type == 'added' ? const Color(0xFF16A34A) : const Color(0xFFD97706),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withAlpha(24),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '×${FinancialUtils.formatQuantity(item.quantity)}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                    if (settings.showItemPrices) ...[
                      const SizedBox(height: 2),
                      Text(
                        FinancialUtils.formatAmount(item.lineTotal, suffix: ''),
                        style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final due = FinancialUtils.getOrderDueAmount(order);
    final prepaid = FinancialUtils.getOrderPrepaidAmount(order);
    final isFinal = FinancialUtils.isFinalStatus(order.status);
    final isReady = controller.isOrderFullyPrepared(order);
    final displayStatus = (isReady && !isFinal && (order.status == 'جديد' || order.status == 'قيد المعالجة'))
        ? 'جاهز للتوصيل'
        : order.status;
    final statusColor = FinancialUtils.statusColor(displayStatus);

    final prepCount = controller.getPreparedCount(order);
    final totalItems = order.items.length;
    final mods = order.modifications;
    final hasMod = mods != null && mods.hasChanges;
    final deliveryTime = settings.showDeliveryTimeBadge
        ? DeliveryTimeUtils.detectForOrder(order)
        : null;

    final phones = TextLinkUtils.splitPhones(order.customerPhone);
    final combinedText = '${order.customerAddress} ${order.orderNote ?? ''}';
    final mapUrl = TextLinkUtils.detectMapLink(combinedText);
    final otherUrls = TextLinkUtils.extractAllUrls(combinedText).where((u) => u != mapUrl).toList();
    final cleanNote = TextLinkUtils.stripUrls(order.orderNote);
    final driverNote = (order.deliveryNotes ?? '').trim();

    final isItemsExpanded = controller.isOrderItemsExpanded(order.id);
    final canCollapseItems = settings.showInlineItems && order.items.length > settings.maxInlineItems;
    final visibleItems = settings.showInlineItems
        ? ((isItemsExpanded || settings.maxInlineItems >= order.items.length)
            ? order.items
            : order.items.take(settings.maxInlineItems).toList())
        : <OrderItem>[];
    final hiddenItemsCount = order.items.length - visibleItems.length;
    final pad = settings.cardDensity == CardDensity.compact ? 12.0 : 14.0;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          border: BorderDirectional(
            start: BorderSide(color: statusColor, width: 5),
          ),
        ),
        child: InkWell(
          onTap: () => InvoiceDetailSheet.show(
            context,
            controller: controller,
            orderId: order.id,
          ),
          child: Padding(
            padding: EdgeInsets.all(pad),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Row
                Row(
                  children: [
                    Text(
                      '#${order.id}',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: statusColor.withAlpha(28),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        displayStatus,
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                    if (hasMod) ...[
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD97706).withAlpha(28),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'معدّل',
                          style: TextStyle(
                            color: Color(0xFFD97706),
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                    if (order.hasPendingSync) ...[
                      const SizedBox(width: 5),
                      const Tooltip(
                        message: 'بانتظار المزامنة',
                        child: Icon(Icons.cloud_upload_outlined, size: 17, color: Color(0xFFD97706)),
                      ),
                    ],
                    const Spacer(),
                    if (order.orderImages.isNotEmpty) ...[
                      GestureDetector(
                        onTap: () => OrderImageLightbox.show(
                          context,
                          images: order.orderImages,
                          initialIndex: 0,
                          activeBaseUrl: controller.apiClient.activeBaseUrl,
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0EA5E9).withAlpha(26),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFF0EA5E9).withAlpha(90)),
                          ),
                          child: Text(
                            '📷 ${order.orderImages.length}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0284C7),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                    if (totalItems > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: hiddenItemsCount > 0
                              ? const Color(0xFFEA580C)
                              : (totalItems > 3 ? const Color(0xFF4F46E5) : theme.colorScheme.secondary)
                                  .withAlpha(24),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          hiddenItemsCount > 0 ? '⚠️ $totalItems أصناف' : '$totalItems أصناف',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: hiddenItemsCount > 0
                                ? Colors.white
                                : (totalItems > 3 ? const Color(0xFF4F46E5) : theme.colorScheme.secondary),
                          ),
                        ),
                      ),
                  ],
                ),

                if (settings.showOrderDate) ...[
                  const SizedBox(height: 4),
                  Text(
                    TextLinkUtils.formatOrderDate(order.orderDate),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontSize: 11.5,
                    ),
                  ),
                ],

                if (deliveryTime != null) ...[
                  const SizedBox(height: 7),
                  DeliveryTimeBadge(info: deliveryTime, compact: true),
                ],

                const SizedBox(height: 8),

                Row(
                  children: [
                    Icon(Icons.person_rounded, size: 18, color: theme.colorScheme.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        order.customerName,
                        style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),

                // Optional Copyable Phone Number Row
                if (settings.showCopyablePhone && phones.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: phones.map((p) {
                      return InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => TextLinkUtils.copyPhone(context, p),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest.withAlpha(130),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.copy_rounded, size: 13),
                              const SizedBox(width: 5),
                              Text(
                                p,
                                textDirection: TextDirection.ltr,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],

                if (order.customerAddress.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.location_on_outlined, size: 16, color: theme.colorScheme.onSurfaceVariant),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          order.customerAddress,
                          maxLines: settings.cardDensity == CardDensity.compact ? 1 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],

                // Quick Contact Buttons (Call, WhatsApp, optional SMS, Map, Links)
                if (settings.showQuickContactButtons && (phones.isNotEmpty || mapUrl != null || otherUrls.isNotEmpty)) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final p in phones) ...[
                        _ActionPill(
                          icon: Icons.call_rounded,
                          label: phones.length > 1 ? p : 'اتصال',
                          color: const Color(0xFF2563EB),
                          onTap: () => TextLinkUtils.callPhone(p),
                        ),
                        _ActionPill(
                          icon: Icons.chat_rounded,
                          label: 'واتس',
                          color: const Color(0xFF16A34A),
                          onTap: () => TextLinkUtils.openWhatsApp(
                            p,
                            message: 'مرحباً ${order.customerName}، معك مندوب التوصيل من لمسات منزلية بخصوص الطلب #${order.id}',
                          ),
                        ),
                        if (settings.showSmsButton)
                          _ActionPill(
                            icon: Icons.sms_outlined,
                            label: 'SMS',
                            color: const Color(0xFF7C3AED),
                            onTap: () => TextLinkUtils.sendSms(
                              p,
                              message: 'مرحباً ${order.customerName}، معك مندوب لمسات منزلية بخصوص الطلب #${order.id}',
                            ),
                          ),
                      ],
                      if (mapUrl != null)
                        _ActionPill(
                          icon: Icons.map_rounded,
                          label: 'الخريطة',
                          color: const Color(0xFF0D9488),
                          onTap: () => TextLinkUtils.openExternalUrl(mapUrl),
                        ),
                      for (final u in otherUrls)
                        _ActionPill(
                          icon: Icons.link_rounded,
                          label: 'رابط',
                          color: const Color(0xFF4F46E5),
                          onTap: () => TextLinkUtils.openExternalUrl(u),
                        ),
                    ],
                  ),
                ],

                // Order notes
                if (settings.showOrderNotesInCard && cleanNote.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.secondaryContainer.withAlpha(75),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '📝 $cleanNote',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w500),
                    ),
                  ),
                ],

                // Driver's own note for Manager
                if (driverNote.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF4F46E5).withAlpha(22),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFF4F46E5).withAlpha(80)),
                    ),
                    child: Text(
                      '💬 ملاحظة المندوب للإدارة: $driverNote',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF4F46E5),
                      ),
                    ),
                  ),
                ],

                // Modifications Banner
                if (settings.showModificationsBanner && hasMod) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD97706).withAlpha(24),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFD97706).withAlpha(90)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '⚠️ تنبيه: تم تعديل أصناف هذا الطلب',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFB45309),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (mods.added.isNotEmpty)
                              _ModTag('+${mods.added.length} مضاف', const Color(0xFF16A34A)),
                            if (mods.increased.isNotEmpty)
                              _ModTag('⬆️ ${mods.increased.length} زيادة', const Color(0xFF2563EB)),
                            if (mods.decreased.isNotEmpty)
                              _ModTag('⬇️ ${mods.decreased.length} إنقاص', const Color(0xFFD97706)),
                            if (mods.removed.isNotEmpty)
                              _ModTag('❌ ${mods.removed.length} ملغي', const Color(0xFFDC2626)),
                          ],
                        ),
                        if (mods.removed.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'الملغية: ${mods.removed.map((r) => r.productName).join('، ')}',
                            style: const TextStyle(fontSize: 11.5, color: Color(0xFFDC2626)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                // Inline Products Basket (Table OR List mode!)
                if (settings.showInlineItems && visibleItems.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest.withAlpha(85),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: theme.colorScheme.outlineVariant.withAlpha(110)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'الأصناف (تجهيز $prepCount/$totalItems)',
                                    style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  if (hiddenItemsCount > 0)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEA580C).withAlpha(28),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: const Color(0xFFEA580C).withAlpha(120)),
                                      ),
                                      child: Text(
                                        'معروض ${visibleItems.length} من $totalItems',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFFEA580C),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => controller.updateDisplaySettings(
                                settings.copyWith(
                                  itemsViewMode: settings.itemsViewMode == ItemsViewMode.table
                                      ? ItemsViewMode.list
                                      : ItemsViewMode.table,
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                child: Icon(
                                  settings.itemsViewMode == ItemsViewMode.table
                                      ? Icons.view_list_rounded
                                      : Icons.table_chart_outlined,
                                  size: 17,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            if (settings.showInlinePrepCheckboxes)
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => controller.toggleAllPrepared(order),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  child: Text(
                                    prepCount >= totalItems ? 'إلغاء الكل' : 'تجهيز الكل ✓',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.bold,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (settings.itemsViewMode == ItemsViewMode.table)
                          _buildItemsTable(context, visibleItems, mods)
                        else
                          _buildItemsList(context, visibleItems, mods),
                        if (hiddenItemsCount > 0) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFEA580C),
                                foregroundColor: Colors.white,
                                minimumSize: const Size(double.infinity, 42),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                elevation: 2,
                              ),
                              onPressed: () => controller.toggleOrderItemsExpanded(order.id),
                              icon: const Icon(Icons.keyboard_double_arrow_down_rounded, size: 20),
                              label: Text(
                                '⚠️ باقي +$hiddenItemsCount منتجات مخفية (إجمالي $totalItems) — اضغط للعرض',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ] else if (canCollapseItems && isItemsExpanded) ...[
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: theme.colorScheme.primary,
                                minimumSize: const Size(double.infinity, 36),
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: () => controller.toggleOrderItemsExpanded(order.id),
                              icon: const Icon(Icons.keyboard_double_arrow_up_rounded, size: 18),
                              label: Text(
                                'إخفاء الأصناف الإضافية (تم عرض الكل $totalItems)',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                // Inline Order Images (Base64 + Network + Relative path)
                if (settings.showOrderImagesInCard && order.orderImages.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  OrderImagesStrip(
                    images: order.orderImages,
                    activeBaseUrl: controller.apiClient.activeBaseUrl,
                    thumbSize: 64,
                  ),
                ],

                // Financial Summary Strip
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer.withAlpha(85),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              order.paymentMethod,
                              style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            if (prepaid > 0)
                              Text(
                                'مدفوع مسبقاً: ${FinancialUtils.formatAmount(prepaid)}',
                                style: const TextStyle(fontSize: 11, color: Color(0xFF16A34A), fontWeight: FontWeight.w600),
                              ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'المطلوب تحصيله',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            FinancialUtils.formatAmount(due),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w900,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Quick Action Bar: ONLY تم التوصيل + فشل التوصيل + ملاحظة (no قيد التوصيل!)
                if (settings.showQuickStatusButtons && !isFinal) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF16A34A),
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: controller.isOrderSubmitting(order.id)
                              ? null
                              : () => _openDeliveryAction(context, 'تم التوصيل'),
                          icon: controller.isOrderSubmitting(order.id)
                              ? const SizedBox(
                                  width: 15,
                                  height: 15,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.check_circle_outline, size: 17),
                          label: const Text('تم التوصيل', style: TextStyle(fontSize: 12.5)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        flex: 3,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFDC2626),
                            side: const BorderSide(color: Color(0xFFDC2626)),
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () => _openDeliveryAction(context, 'فشل'),
                          icon: const Icon(Icons.cancel_outlined, size: 17),
                          label: const Text('فشل التوصيل', style: TextStyle(fontSize: 12.5)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      IconButton.filledTonal(
                        tooltip: 'إضافة ملاحظة للطلب',
                        onPressed: () => AddNoteSheet.show(
                          context,
                          controller: controller,
                          order: order,
                        ),
                        icon: const Icon(Icons.edit_note_rounded, size: 22),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TblHeader extends StatelessWidget {
  final String text;
  const _TblHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 6),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionPill({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withAlpha(24),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withAlpha(75)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModTag extends StatelessWidget {
  final String text;
  final Color color;

  const _ModTag(this.text, this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withAlpha(26),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.bold),
      ),
    );
  }
}


class _StorePendingAlertCard extends StatelessWidget {
  final StorePendingAlert alert;

  const _StorePendingAlertCard({required this.alert});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    const amberBorder = Color(0xFFD97706);
    const orangeAccent = Color(0xFFEA580C);

    return Card(
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      color: isDark ? const Color(0xFF2D220D) : const Color(0xFFFFFBEB),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: amberBorder, width: 1.5),
      ),
      child: Container(
        decoration: const BoxDecoration(
          border: BorderDirectional(
            start: BorderSide(color: orangeAccent, width: 5),
          ),
        ),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '🛍️ طلب متجر جديد #${alert.storeOrderId}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: isDark ? const Color(0xFFFDE68A) : const Color(0xFF92400E),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: orangeAccent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    '⏳ بحاجة لمراجعة الموظف',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 12,
              runSpacing: 6,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.person_rounded, size: 16, color: amberBorder),
                    const SizedBox(width: 4),
                    Text(
                      alert.customerName,
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                if (alert.region.trim().isNotEmpty)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.location_on_outlined, size: 16, color: amberBorder),
                      const SizedBox(width: 3),
                      Text(alert.region.trim(), style: theme.textTheme.bodySmall),
                    ],
                  ),
                if (alert.itemsCount > 0)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.inventory_2_outlined, size: 15, color: amberBorder),
                      const SizedBox(width: 3),
                      Text(
                        '${alert.itemsCount} أصناف',
                        style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.payments_outlined, size: 15, color: amberBorder),
                    const SizedBox(width: 3),
                    Text(
                      FinancialUtils.formatAmount(alert.totalAmount),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: orangeAccent,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (alert.address.trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                alert.address.trim(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: orangeAccent.withAlpha(24),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: orangeAccent.withAlpha(90)),
              ),
              child: const Text(
                '📞 يرجى التواصل مع الموظف لمراجعة واعتماد الطلب وتجهيزه للتوصيل.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFC2410C),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
