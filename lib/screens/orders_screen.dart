import 'package:flutter/material.dart';
import '../models/display_settings.dart';
import '../models/driver_models.dart';
import '../services/driver_controller.dart';
import '../utils/financial_utils.dart';
import '../utils/text_link_utils.dart';
import 'delivery_update_sheet.dart';
import 'display_settings_screen.dart';
import 'invoice_detail_sheet.dart';
import 'swipe_cards_screen.dart';

class OrdersScreen extends StatelessWidget {
  final DriverController controller;

  const OrdersScreen({super.key, required this.controller});

  static const List<({String value, String label})> _statusOptions = [
    (value: '', label: 'الكل'),
    (value: 'جديد', label: 'جديد'),
    (value: 'مُسند لمندوب', label: 'مُسند لمندوب'),
    (value: 'جاهز للتوصيل', label: 'جاهز للتوصيل'),
    (value: 'قيد التوصيل', label: 'قيد التوصيل'),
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
                  // 1. Hero Gradient Balance Card (Cloud Parity + Upgraded)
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
                              const Expanded(
                                child: Text(
                                  'المبلغ المستحق عليك للمحل',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.white.withAlpha(35),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Text(
                                  'إجمالي كلي',
                                  style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Text(
                                  FinancialUtils.formatAmount(account.balance.abs()),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 26,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: theme.colorScheme.primary,
                                  minimumSize: const Size(0, 38),
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                ),
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => SwipeCardsScreen(controller: controller),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.style_rounded, size: 18),
                                label: Text('البطاقات (${controller.activePendingOrdersCount})'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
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

                  // 2. Cloud-Parity 4-Card Dashboard Stats Grid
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
                          value: '${stats.deliveriesCount}',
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

                  // 3. Filter & Sort Row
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

                  // 4. Horizontal Status Chips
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

  void _openLightbox(BuildContext context, String url) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.5,
              child: Center(
                child: Image.network(
                  url,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('تعذر تحميل الصورة', style: TextStyle(color: Colors.white)),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 8,
              left: 8,
              child: IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: Colors.black54),
                onPressed: () => Navigator.of(ctx).pop(),
                icon: const Icon(Icons.close, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _quickStatus(BuildContext context, String status) async {
    if (status == 'تم التوصيل' && FinancialUtils.getOrderDueAmount(order) > 0) {
      await DeliveryUpdateSheet.show(
        context,
        controller: controller,
        order: order,
        initialStatus: 'تم التوصيل',
      );
      return;
    }
    if (status == 'فشل') {
      await DeliveryUpdateSheet.show(
        context,
        controller: controller,
        order: order,
        initialStatus: 'فشل',
      );
      return;
    }
    final res = await controller.submitDeliveryUpdate(
      order: order,
      deliveryStatus: status,
      paymentMethod: order.paymentMethod,
      cashCollected: 0,
      walletCollected: 0,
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

    final phones = TextLinkUtils.splitPhones(order.customerPhone);
    final combinedText = '${order.customerAddress} ${order.orderNote ?? ''}';
    final mapUrl = TextLinkUtils.detectMapLink(combinedText);
    final otherUrls = TextLinkUtils.extractAllUrls(combinedText).where((u) => u != mapUrl).toList();
    final cleanNote = TextLinkUtils.stripUrls(order.orderNote);

    final visibleItems = settings.showInlineItems
        ? (settings.maxInlineItems >= order.items.length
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
                // Row 1: Order ID, Status, Mod Badge, Items Count, Due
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
                    if (totalItems > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: (totalItems > 3 ? const Color(0xFF4F46E5) : theme.colorScheme.secondary)
                              .withAlpha(24),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '$totalItems أصناف',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: totalItems > 3 ? const Color(0xFF4F46E5) : theme.colorScheme.secondary,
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

                const SizedBox(height: 8),

                // Customer Name, Address, Phones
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

                // Quick Multi-Phone Call / WhatsApp / Map Buttons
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

                // Notes inside card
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

                // Modifications Banner & Removed Items (Cloud Parity)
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

                // Inline Products List (Cloud Parity + Interactive Prep Checklist)
                if (settings.showInlineItems && visibleItems.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest.withAlpha(90),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: theme.colorScheme.outlineVariant.withAlpha(110)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'الأصناف (تجهيز $prepCount/$totalItems)',
                              style: theme.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            if (settings.showInlinePrepCheckboxes)
                              InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => controller.toggleAllPrepared(order),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  child: Text(
                                    prepCount >= totalItems ? 'إلغاء التجهيز' : 'تجهيز الكل ✓',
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
                        ...visibleItems.map((item) {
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
                                        checked
                                            ? Icons.check_box_rounded
                                            : Icons.check_box_outline_blank_rounded,
                                        size: 20,
                                        color: checked
                                            ? const Color(0xFF16A34A)
                                            : theme.colorScheme.onSurfaceVariant,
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
                                        if (item.variantLabel != null && item.variantLabel!.isNotEmpty)
                                          Text(
                                            item.variantLabel!,
                                            style: theme.textTheme.labelSmall?.copyWith(
                                              color: theme.colorScheme.primary,
                                            ),
                                          ),
                                        if (item.note != null && item.note!.isNotEmpty)
                                          Text(
                                            '📌 ${item.note}',
                                            style: theme.textTheme.labelSmall?.copyWith(
                                              color: const Color(0xFFD97706),
                                            ),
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
                                              itemMod.type == 'added'
                                                  ? const Color(0xFF16A34A)
                                                  : const Color(0xFFD97706),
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
                                          style: theme.textTheme.labelSmall?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                        if (hiddenItemsCount > 0) ...[
                          const Divider(height: 10),
                          Center(
                            child: Text(
                              '+$hiddenItemsCount أصناف إضافية — اضغط لعرض الفاتورة الكاملة',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],

                // Inline Order Images Thumbnails
                if (settings.showOrderImagesInCard && order.orderImages.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 58,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: order.orderImages.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (ctx, i) {
                        final fullUrl = controller.apiClient.resolveMediaUrl(order.orderImages[i]);
                        return GestureDetector(
                          onTap: () => _openLightbox(context, fullUrl),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.network(
                              fullUrl,
                              width: 58,
                              height: 58,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                width: 58,
                                height: 58,
                                color: theme.colorScheme.surfaceContainerHighest,
                                child: const Icon(Icons.broken_image_outlined, size: 20),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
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

                // Quick Status Update Buttons
                if (settings.showQuickStatusButtons && !isFinal) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                          ),
                          onPressed: () => _quickStatus(context, 'قيد التوصيل'),
                          child: const Text('قيد التوصيل', style: TextStyle(fontSize: 12)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF16A34A),
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                          ),
                          onPressed: () => _quickStatus(context, 'تم التوصيل'),
                          child: const Text('تم التوصيل', style: TextStyle(fontSize: 12)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFDC2626),
                          minimumSize: const Size(0, 38),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        onPressed: () => _quickStatus(context, 'فشل'),
                        child: const Text('فشل', style: TextStyle(fontSize: 12)),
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
