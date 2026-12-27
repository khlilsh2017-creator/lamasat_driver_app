import 'package:flutter/material.dart';
import '../models/driver_models.dart';
import '../services/driver_controller.dart';
import '../utils/financial_utils.dart';
import '../utils/text_link_utils.dart';
import 'delivery_update_sheet.dart';
import 'invoice_detail_sheet.dart';
import 'swipe_cards_screen.dart';

class OrdersScreen extends StatelessWidget {
  final DriverController controller;

  const OrdersScreen({super.key, required this.controller});

  static const List<({String value, String label})> _statusOptions = [
    (value: '', label: 'الكل'),
    (value: 'مُسند لمندوب', label: 'مُسند لمندوب'),
    (value: 'جاهز للتوصيل', label: 'جاهز للتوصيل'),
    (value: 'قيد التوصيل', label: 'قيد التوصيل'),
    (value: 'تم التسليم', label: 'تم التسليم'),
    (value: 'فشل التسليم', label: 'فشل التسليم'),
    (value: 'مرتجع جزئي', label: 'مرتجع جزئي'),
    (value: 'مرتجع كلي', label: 'مرتجع كلي'),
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
    final orders = controller.filteredOrders;
    final account = controller.account;

    return RefreshIndicator(
      onRefresh: () => controller.refreshOrders(),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                children: [
                  // Balance & active orders banner
                  Card(
                    color: theme.colorScheme.primaryContainer.withAlpha(110),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'رصيد المندوب',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: theme.colorScheme.onPrimaryContainer,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  FinancialUtils.formatAmount(account.balance),
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          FilledButton.icon(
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
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Period selector + reset
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: controller.periodFilter,
                          isDense: true,
                          decoration: const InputDecoration(
                            labelText: 'الفترة الزمنية',
                            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          ),
                          items: _periodOptions
                              .map((p) => DropdownMenuItem(value: p.value, child: Text(p.label)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) controller.setFilters(period: v);
                          },
                        ),
                      ),
                      if (controller.statusFilter.isNotEmpty || controller.periodFilter != 'all') ...[
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          tooltip: 'إعادة تعيين الفلاتر',
                          onPressed: controller.resetFilters,
                          icon: const Icon(Icons.filter_alt_off_rounded),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  // Horizontal status chips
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
                      Icon(Icons.inbox_rounded, size: 56, color: theme.colorScheme.outline),
                      const SizedBox(height: 10),
                      Text(
                        'لا توجد طلبات مطابقة للفلتر الحالي',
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
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              sliver: SliverList.separated(
                itemCount: orders.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  return _OrderCard(
                    controller: controller,
                    order: orders[index],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final DriverController controller;
  final DriverOrder order;

  const _OrderCard({
    required this.controller,
    required this.order,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final due = FinancialUtils.getOrderDueAmount(order);
    final statusColor = FinancialUtils.statusColor(order.status);
    final isFinal = FinancialUtils.isFinalStatus(order.status);
    final prepCount = controller.getPreparedCount(order);
    final totalItems = order.items.length;
    final mapUrl = TextLinkUtils.detectMapLink(order.customerAddress) ??
        TextLinkUtils.detectMapLink(order.orderNote);

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => InvoiceDetailSheet.show(
          context,
          controller: controller,
          orderId: order.id,
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '#${order.id}',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: statusColor.withAlpha(26),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      order.status,
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  if (order.hasPendingSync) ...[
                    const SizedBox(width: 6),
                    const Tooltip(
                      message: 'بانتظار المزامنة مع السيرفر',
                      child: Icon(Icons.cloud_upload_outlined, size: 18, color: Color(0xFFD97706)),
                    ),
                  ],
                  const Spacer(),
                  Text(
                    FinancialUtils.formatAmount(due),
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                order.customerName,
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              if (order.customerAddress.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  order.customerAddress,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _MiniChip(
                    icon: Icons.payments_outlined,
                    label: order.paymentMethod,
                  ),
                  if (totalItems > 0)
                    _MiniChip(
                      icon: Icons.checklist_rounded,
                      label: 'تجهيز $prepCount/$totalItems',
                      highlight: prepCount >= totalItems,
                    ),
                  if (order.orderImages.isNotEmpty)
                    _MiniChip(
                      icon: Icons.photo_library_outlined,
                      label: '${order.orderImages.length} صور',
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  if (order.customerPhone.isNotEmpty)
                    IconButton.filledTonal(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'اتصال',
                      onPressed: () => TextLinkUtils.callPhone(order.customerPhone),
                      icon: const Icon(Icons.call_rounded, size: 18),
                    ),
                  if (order.customerPhone.isNotEmpty) ...[
                    const SizedBox(width: 6),
                    IconButton.filledTonal(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'واتساب',
                      onPressed: () => TextLinkUtils.openWhatsApp(order.customerPhone),
                      icon: const Icon(Icons.chat_rounded, size: 18),
                    ),
                  ],
                  if (mapUrl != null) ...[
                    const SizedBox(width: 6),
                    IconButton.filledTonal(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'فتح الخريطة',
                      onPressed: () => TextLinkUtils.openExternalUrl(mapUrl),
                      icon: const Icon(Icons.map_rounded, size: 18),
                    ),
                  ],
                  const Spacer(),
                  if (!isFinal)
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: () => DeliveryUpdateSheet.show(
                        context,
                        controller: controller,
                        order: order,
                      ),
                      icon: const Icon(Icons.local_shipping_outlined, size: 18),
                      label: const Text('تحديث التوصيل'),
                    )
                  else
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onPressed: () => InvoiceDetailSheet.show(
                        context,
                        controller: controller,
                        orderId: order.id,
                      ),
                      child: const Text('عرض الفاتورة'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool highlight;

  const _MiniChip({
    required this.icon,
    required this.label,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bg = highlight
        ? const Color(0xFF16A34A).withAlpha(26)
        : theme.colorScheme.surfaceContainerHighest.withAlpha(150);
    final fg = highlight ? const Color(0xFF16A34A) : theme.colorScheme.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
          ),
        ],
      ),
    );
  }
}
