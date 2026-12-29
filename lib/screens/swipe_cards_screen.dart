import 'package:flutter/material.dart';
import '../models/driver_models.dart';
import '../services/driver_controller.dart';
import '../utils/delivery_time_utils.dart';
import '../utils/financial_utils.dart';
import '../widgets/delivery_time_badge.dart';
import '../widgets/item_variant_badge.dart';
import '../utils/text_link_utils.dart';
import '../widgets/order_images_strip.dart';
import 'add_note_sheet.dart';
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
  late String _selectedPeriod;

  static const List<(String, String)> _periodOptions = [
    ('today', 'اليوم'),
    ('last2days', 'آخر يومين'),
    ('week', 'الأسبوع'),
    ('month', 'الشهر'),
    ('all', 'الكل'),
  ];

  @override
  void initState() {
    super.initState();
    _selectedPeriod = widget.controller.periodFilter.isEmpty
        ? 'all'
        : widget.controller.periodFilter;
  }

  String _periodLabel(String key) {
    for (final opt in _periodOptions) {
      if (opt.$1 == key) return opt.$2;
    }
    return 'الكل';
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _quickDeliver(DriverOrder order) async {
    if (FinancialUtils.getOrderDueAmount(order) > 0) {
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
      deliveryStatus: 'تم التوصيل',
      paymentMethod: 'نقدي',
      cashCollected: 0,
      walletCollected: 0,
      notes: order.deliveryNotes ?? '',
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
        final settings = widget.controller.displaySettings;
        final orders = widget.initialOrders != null
            ? widget.controller
                .activeOrdersForPeriod(_selectedPeriod)
                .where((o) => widget.initialOrders!.any((init) => init.id == o.id))
                .toList()
            : widget.controller.activeOrdersForPeriod(_selectedPeriod);

        final theme = Theme.of(context);
        final safeIndex = orders.isEmpty ? 0 : _currentIndex.clamp(0, orders.length - 1);
        final periodTitle = _periodLabel(_selectedPeriod);

        final periodBar = Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _periodOptions.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (ctx, i) {
                final opt = _periodOptions[i];
                final isSelected = _selectedPeriod == opt.$1;
                return ChoiceChip(
                  label: Text(opt.$2, style: const TextStyle(fontSize: 12)),
                  selected: isSelected,
                  visualDensity: VisualDensity.compact,
                  onSelected: (v) {
                    if (!v || isSelected) return;
                    setState(() {
                      _selectedPeriod = opt.$1;
                      _currentIndex = 0;
                    });
                    if (_pageController.hasClients) {
                      _pageController.jumpToPage(0);
                    }
                  },
                );
              },
            ),
          ),
        );

        return Scaffold(
          appBar: AppBar(
            title: Text(
              orders.isEmpty
                  ? 'البطاقات السريعة • $periodTitle'
                  : 'البطاقات • $periodTitle (${safeIndex + 1} / ${orders.length})',
            ),
          ),
          body: Column(
            children: [
              periodBar,
              Expanded(
                child: orders.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.celebration_rounded, size: 64, color: theme.colorScheme.primary),
                              const SizedBox(height: 12),
                              Text(
                                'لا توجد طلبات نشطة في فترة ($periodTitle)',
                                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'يمكنك اختيار فترة أخرى من الأعلى.',
                                textAlign: TextAlign.center,
                              ),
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
                          final phones = TextLinkUtils.splitPhones(order.customerPhone);
                          final mapUrl = TextLinkUtils.detectMapLink(order.customerAddress) ??
                              TextLinkUtils.detectMapLink(order.orderNote);
                          final prepCount = widget.controller.getPreparedCount(order);
                          final totalItems = order.items.length;
                          final statusColor = FinancialUtils.statusColor(order.status);
                          final deliveryTime = settings.showDeliveryTimeBadge
                              ? DeliveryTimeUtils.detectForOrder(order)
                              : null;

                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
                            child: Card(
                              elevation: 3,
                              child: Padding(
                                padding: const EdgeInsets.all(18),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Expanded(
                                      child: SingleChildScrollView(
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
                                    if (deliveryTime != null) ...[
                                      const SizedBox(height: 8),
                                      Align(
                                        alignment: AlignmentDirectional.centerStart,
                                        child: DeliveryTimeBadge(info: deliveryTime),
                                      ),
                                    ],
                                    const SizedBox(height: 10),
                                    Text(
                                      order.customerName,
                                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                                    ),
                                    if (settings.showCopyablePhone && phones.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 6,
                                        children: phones
                                            .map(
                                              (p) => ActionChip(
                                                avatar: const Icon(Icons.copy_rounded, size: 14),
                                                label: Text(p, textDirection: TextDirection.ltr),
                                                onPressed: () => TextLinkUtils.copyPhone(context, p),
                                              ),
                                            )
                                            .toList(),
                                      ),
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
                                          const Text('المطلوب تحصيله (نقدي):', style: TextStyle(fontWeight: FontWeight.w600)),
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
                                        Expanded(
                                          child: Text(
                                            'الأصناف: $totalItems (مُجهز: $prepCount)',
                                            style: TextStyle(
                                              fontWeight: totalItems > 3 ? FontWeight.w800 : FontWeight.w600,
                                              color: totalItems > 3 ? const Color(0xFFEA580C) : null,
                                            ),
                                          ),
                                        ),
                                        if (totalItems > 3)
                                          FilledButton.icon(
                                            style: FilledButton.styleFrom(
                                              backgroundColor: const Color(0xFFEA580C),
                                              foregroundColor: Colors.white,
                                              visualDensity: VisualDensity.compact,
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                            ),
                                            onPressed: () => InvoiceDetailSheet.show(
                                              context,
                                              controller: widget.controller,
                                              orderId: order.id,
                                            ),
                                            icon: const Icon(Icons.inventory_2_outlined, size: 16),
                                            label: Text(
                                              'عرض كل الأصناف ($totalItems)',
                                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                            ),
                                          )
                                        else
                                          TextButton.icon(
                                            onPressed: () => InvoiceDetailSheet.show(
                                              context,
                                              controller: widget.controller,
                                              orderId: order.id,
                                            ),
                                            icon: const Icon(Icons.receipt_long_outlined, size: 18),
                                            label: const Text('التفاصيل والجدول'),
                                          ),
                                      ],
                                    ),
                                    if (order.items.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                        decoration: BoxDecoration(
                                          color: theme.colorScheme.surfaceContainerHighest.withAlpha(110),
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(
                                            color: theme.colorScheme.outlineVariant.withAlpha(140),
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            ...order.items.take(3).map(
                                              (item) => Padding(
                                                padding: const EdgeInsets.only(bottom: 5),
                                                child: Row(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      '×${FinancialUtils.formatQuantity(item.quantity)} ',
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        fontWeight: FontWeight.bold,
                                                        color: theme.colorScheme.primary,
                                                      ),
                                                    ),
                                                    Expanded(
                                                      child: Wrap(
                                                        spacing: 6,
                                                        runSpacing: 4,
                                                        crossAxisAlignment: WrapCrossAlignment.center,
                                                        children: [
                                                          Text(
                                                            item.productName,
                                                            style: const TextStyle(
                                                              fontSize: 12.5,
                                                              fontWeight: FontWeight.w600,
                                                            ),
                                                          ),
                                                          if (item.hasVariantLabel || item.isFullSet)
                                                            ItemVariantBadge(item: item, compact: true),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ),
                                            if (order.items.length > 3)
                                              Text(
                                                '+ ${order.items.length - 3} أصناف أخرى — اضغط لعرض الكل',
                                                style: const TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: Color(0xFFEA580C),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      children: [
                                        for (final p in phones) ...[
                                          OutlinedButton.icon(
                                            onPressed: () => TextLinkUtils.callPhone(p),
                                            icon: const Icon(Icons.call_rounded, size: 18),
                                            label: const Text('اتصال'),
                                          ),
                                          OutlinedButton.icon(
                                            onPressed: () => TextLinkUtils.openWhatsApp(p),
                                            icon: const Icon(Icons.chat_rounded, size: 18),
                                            label: const Text('واتساب'),
                                          ),
                                          if (settings.showSmsButton)
                                            OutlinedButton.icon(
                                              onPressed: () => TextLinkUtils.sendSms(p),
                                              icon: const Icon(Icons.sms_outlined, size: 18),
                                              label: const Text('SMS'),
                                            ),
                                        ],
                                        if (mapUrl != null)
                                          OutlinedButton.icon(
                                            onPressed: () => TextLinkUtils.openExternalUrl(mapUrl),
                                            icon: const Icon(Icons.map_rounded, size: 18),
                                            label: const Text('الخريطة'),
                                          ),
                                      ],
                                    ),
                                    if (order.orderImages.isNotEmpty) ...[
                                      const SizedBox(height: 12),
                                      OrderImagesStrip(
                                        images: order.orderImages,
                                        activeBaseUrl: widget.controller.apiClient.activeBaseUrl,
                                        thumbSize: 64,
                                      ),
                                    ],
                                          ],
                                        ),
                                      ),
                                    ),
                                    const Divider(height: 16),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: FilledButton.icon(
                                            style: FilledButton.styleFrom(
                                              backgroundColor: const Color(0xFF16A34A),
                                            ),
                                            onPressed: widget.controller.isOrderSubmitting(order.id)
                                                ? null
                                                : () => _quickDeliver(order),
                                            icon: widget.controller.isOrderSubmitting(order.id)
                                                ? const SizedBox(
                                                    width: 16,
                                                    height: 16,
                                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                                  )
                                                : const Icon(Icons.check_circle_outline, size: 18),
                                            label: const Text('تم التوصيل'),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: OutlinedButton.icon(
                                            style: OutlinedButton.styleFrom(
                                              foregroundColor: const Color(0xFFDC2626),
                                              side: const BorderSide(color: Color(0xFFDC2626)),
                                            ),
                                            onPressed: () => DeliveryUpdateSheet.show(
                                              context,
                                              controller: widget.controller,
                                              order: order,
                                              initialStatus: 'فشل',
                                            ),
                                            icon: const Icon(Icons.cancel_outlined, size: 18),
                                            label: const Text('فشل التوصيل'),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    FilledButton.tonalIcon(
                                      onPressed: () => AddNoteSheet.show(
                                        context,
                                        controller: widget.controller,
                                        order: order,
                                      ),
                                      icon: const Icon(Icons.edit_note_rounded, size: 18),
                                      label: const Text('إضافة ملاحظة للطلب (للإدارة)'),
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
              ),
            ],
          ),
        );
      },
    );
  }
}
