import 'package:flutter/material.dart';
import '../models/driver_models.dart';
import '../services/driver_controller.dart';
import '../utils/financial_utils.dart';
import '../utils/text_link_utils.dart';
import 'delivery_update_sheet.dart';
import 'invoice_detail_sheet.dart';

class SwipeCardsScreen extends StatefulWidget {
  final DriverController controller;
  final List<DriverOrder>? initialOrders;

  const SwipeCardsScreen({
    super.key,
    required this.controller,
    this.initialOrders,
  });

  @override
  State<SwipeCardsScreen> createState() => _SwipeCardsScreenState();
}

class _SwipeCardsScreenState extends State<SwipeCardsScreen> {
  final PageController _pageController = PageController(viewportFraction: 0.92);
  int _currentIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _quickStatus(DriverOrder order, String status) async {
    if (status == 'تم التوصيل' && FinancialUtils.getOrderDueAmount(order) > 0) {
      await DeliveryUpdateSheet.show(
        context,
        controller: widget.controller,
        order: order,
        initialStatus: 'تم التوصيل',
      );
      return;
    }

    final res = await widget.controller.submitDeliveryUpdate(
      order: order,
      deliveryStatus: status,
      paymentMethod: order.paymentMethod,
      cashCollected: 0,
      walletCollected: 0,
    );
    if (!mounted) return;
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
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final orders = widget.initialOrders != null
            ? widget.controller.allOrders
                .where((o) => widget.initialOrders!.any((init) => init.id == o.id))
                .where((o) => FinancialUtils.isActivePendingOrder(o))
                .toList()
            : widget.controller.activePendingOrders;

        final theme = Theme.of(context);
        final safeIndex = orders.isEmpty ? 0 : _currentIndex.clamp(0, orders.length - 1);

        return Scaffold(
          appBar: AppBar(
            title: Text(
              orders.isEmpty
                  ? 'وضع البطاقات السريعة'
                  : 'البطاقات السريعة (${safeIndex + 1} / ${orders.length})',
            ),
          ),
          body: orders.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.celebration_rounded, size: 64, color: theme.colorScheme.primary),
                        const SizedBox(height: 12),
                        Text(
                          'لا توجد طلبات نشطة حالياً!',
                          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        const Text('تم إنجاز جميع الطلبات المسندة إليك.'),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: orders.length,
                        onPageChanged: (i) => setState(() => _currentIndex = i),
                        itemBuilder: (context, index) {
                          final order = orders[index];
                          final due = FinancialUtils.getOrderDueAmount(order);
                          final mapUrl = TextLinkUtils.detectMapLink(order.customerAddress) ??
                              TextLinkUtils.detectMapLink(order.orderNote);
                          final prepCount = widget.controller.getPreparedCount(order);
                          final totalItems = order.items.length;
                          final statusColor = FinancialUtils.statusColor(order.status);

                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
                            child: Card(
                              elevation: 3,
                              child: Padding(
                                padding: const EdgeInsets.all(18),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'طلب #${order.id}',
                                          style: theme.textTheme.titleLarge?.copyWith(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: statusColor.withAlpha(28),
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
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      order.customerName,
                                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                                    ),
                                    if (order.customerPhone.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(order.customerPhone, textDirection: TextDirection.ltr),
                                    ],
                                    if (order.customerAddress.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Row(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Icon(Icons.location_on_outlined, size: 18),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              order.customerAddress,
                                              maxLines: 3,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                    const SizedBox(height: 14),
                                    Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.primaryContainer.withAlpha(100),
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          const Text('المطلوب تحصيله:', style: TextStyle(fontWeight: FontWeight.w600)),
                                          Text(
                                            FinancialUtils.formatAmount(due),
                                            style: theme.textTheme.titleLarge?.copyWith(
                                              fontWeight: FontWeight.bold,
                                              color: theme.colorScheme.primary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text('الأصناف: $totalItems (مُجهز: $prepCount)'),
                                        TextButton.icon(
                                          onPressed: () => InvoiceDetailSheet.show(
                                            context,
                                            controller: widget.controller,
                                            orderId: order.id,
                                          ),
                                          icon: const Icon(Icons.receipt_long_outlined, size: 18),
                                          label: const Text('التفاصيل والتجهيز'),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        if (order.customerPhone.isNotEmpty)
                                          OutlinedButton.icon(
                                            onPressed: () => TextLinkUtils.callPhone(order.customerPhone),
                                            icon: const Icon(Icons.call_rounded, size: 18),
                                            label: const Text('اتصال'),
                                          ),
                                        if (order.customerPhone.isNotEmpty)
                                          OutlinedButton.icon(
                                            onPressed: () => TextLinkUtils.openWhatsApp(order.customerPhone),
                                            icon: const Icon(Icons.chat_rounded, size: 18),
                                            label: const Text('واتساب'),
                                          ),
                                        if (mapUrl != null)
                                          OutlinedButton.icon(
                                            onPressed: () => TextLinkUtils.openExternalUrl(mapUrl),
                                            icon: const Icon(Icons.map_rounded, size: 18),
                                            label: const Text('الخريطة'),
                                          ),
                                      ],
                                    ),
                                    const Spacer(),
                                    const Divider(height: 20),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: FilledButton.tonal(
                                            onPressed: () => _quickStatus(order, 'قيد التوصيل'),
                                            child: const Text('قيد التوصيل'),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: FilledButton(
                                            style: FilledButton.styleFrom(
                                              backgroundColor: const Color(0xFF16A34A),
                                            ),
                                            onPressed: () => _quickStatus(order, 'تم التوصيل'),
                                            child: const Text('تم التوصيل'),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: const Color(0xFFDC2626),
                                      ),
                                      onPressed: () => DeliveryUpdateSheet.show(
                                        context,
                                        controller: widget.controller,
                                        order: order,
                                        initialStatus: 'فشل',
                                      ),
                                      icon: const Icon(Icons.cancel_outlined, size: 18),
                                      label: const Text('تسجيل فشل التسليم'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton.filledTonal(
                            onPressed: safeIndex > 0
                                ? () => _pageController.previousPage(
                                      duration: const Duration(milliseconds: 250),
                                      curve: Curves.easeOut,
                                    )
                                : null,
                            icon: const Icon(Icons.arrow_back_rounded),
                          ),
                          Text(
                            'اسحب البطاقة للتنقل السريع',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          IconButton.filledTonal(
                            onPressed: safeIndex < orders.length - 1
                                ? () => _pageController.nextPage(
                                      duration: const Duration(milliseconds: 250),
                                      curve: Curves.easeOut,
                                    )
                                : null,
                            icon: const Icon(Icons.arrow_forward_rounded),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        );
      },
    );
  }
}
