import 'package:flutter/material.dart';
import '../models/driver_models.dart';
import '../services/driver_controller.dart';
import '../utils/financial_utils.dart';
import '../utils/text_link_utils.dart';
import 'delivery_update_sheet.dart';

class InvoiceDetailSheet extends StatefulWidget {
  final DriverController controller;
  final int orderId;

  const InvoiceDetailSheet({
    super.key,
    required this.controller,
    required this.orderId,
  });

  static Future<void> show(
    BuildContext context, {
    required DriverController controller,
    required int orderId,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.92,
        child: InvoiceDetailSheet(controller: controller, orderId: orderId),
      ),
    );
  }

  @override
  State<InvoiceDetailSheet> createState() => _InvoiceDetailSheetState();
}

class _InvoiceDetailSheetState extends State<InvoiceDetailSheet> {
  bool _loadingItems = false;

  @override
  void initState() {
    super.initState();
    _ensureItemsLoaded();
  }

  Future<void> _ensureItemsLoaded() async {
    final current = widget.controller.findOrderById(widget.orderId);
    if (current == null || current.items.isEmpty) {
      setState(() => _loadingItems = true);
      await widget.controller.refreshOrderItems(widget.orderId);
      if (mounted) setState(() => _loadingItems = false);
    }
  }

  void _openImageLightbox(String url) {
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

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final order = widget.controller.findOrderById(widget.orderId);
        if (order == null) {
          return const Center(child: Text('الطلب غير موجود'));
        }

        final theme = Theme.of(context);
        final due = FinancialUtils.getOrderDueAmount(order);
        final prepaid = FinancialUtils.getOrderPrepaidAmount(order);
        final deliveryFeeDue = FinancialUtils.getDeliveryFeeDue(order);
        final statusColor = FinancialUtils.statusColor(order.status);
        final isFinal = FinancialUtils.isFinalStatus(order.status);

        final preparedCount = widget.controller.getPreparedCount(order);
        final totalItems = order.items.length;
        final prepProgress = totalItems > 0 ? preparedCount / totalItems : 0.0;
        final mods = order.modifications;

        final noteUrls = TextLinkUtils.extractAllUrls(order.orderNote);
        final cleanNote = TextLinkUtils.stripUrls(order.orderNote);
        final addressMapLink = TextLinkUtils.detectMapLink(order.customerAddress) ??
            TextLinkUtils.detectMapLink(order.orderNote);

        return Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'فاتورة #${order.id}',
                              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(width: 8),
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
                        const SizedBox(height: 2),
                        Text(
                          TextLinkUtils.formatOrderDate(order.orderDate),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Customer card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.person_rounded, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  order.customerName,
                                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          if (order.customerPhone.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(Icons.phone_outlined, size: 18),
                                const SizedBox(width: 8),
                                Text(order.customerPhone, textDirection: TextDirection.ltr),
                              ],
                            ),
                          ],
                          if (order.customerAddress.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(Icons.location_on_outlined, size: 18),
                                const SizedBox(width: 8),
                                Expanded(child: Text(order.customerAddress)),
                              ],
                            ),
                          ],
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (order.customerPhone.isNotEmpty)
                                FilledButton.tonalIcon(
                                  onPressed: () => TextLinkUtils.callPhone(order.customerPhone),
                                  icon: const Icon(Icons.call_rounded, size: 18),
                                  label: const Text('اتصال'),
                                ),
                              if (order.customerPhone.isNotEmpty)
                                FilledButton.tonalIcon(
                                  onPressed: () => TextLinkUtils.openWhatsApp(
                                    order.customerPhone,
                                    message: 'مرحباً ${order.customerName}، معك مندوب التوصيل من لمسات منزلية بخصوص الطلب #${order.id}',
                                  ),
                                  icon: const Icon(Icons.chat_rounded, size: 18),
                                  label: const Text('واتساب'),
                                ),
                              if (addressMapLink != null)
                                FilledButton.tonalIcon(
                                  onPressed: () => TextLinkUtils.openExternalUrl(addressMapLink),
                                  icon: const Icon(Icons.map_rounded, size: 18),
                                  label: const Text('فتح الخريطة'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Order notes & links
                  if (cleanNote.isNotEmpty || noteUrls.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Card(
                      color: theme.colorScheme.secondaryContainer.withAlpha(80),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.sticky_note_2_outlined, size: 18),
                                SizedBox(width: 6),
                                Text('ملاحظات الطلب', style: TextStyle(fontWeight: FontWeight.bold)),
                              ],
                            ),
                            if (cleanNote.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(cleanNote),
                            ],
                            if (noteUrls.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: noteUrls.map((u) {
                                  final isMap = TextLinkUtils.isMapUrl(u);
                                  return ActionChip(
                                    avatar: Icon(isMap ? Icons.map_outlined : Icons.link_rounded, size: 16),
                                    label: Text(isMap ? 'فتح رابط الموقع' : 'فتح الرابط المرفق'),
                                    onPressed: () => TextLinkUtils.openExternalUrl(u),
                                  );
                                }).toList(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],

                  // Order images lightbox strip
                  if (order.orderImages.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'صور الموديلات المطلوبة (${order.orderImages.length})',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  'انقر للتكبير',
                                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              height: 76,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: order.orderImages.length,
                                separatorBuilder: (_, __) => const SizedBox(width: 10),
                                itemBuilder: (_, i) {
                                  final fullUrl = widget.controller.apiClient.resolveMediaUrl(order.orderImages[i]);
                                  return GestureDetector(
                                    onTap: () => _openImageLightbox(fullUrl),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Image.network(
                                        fullUrl,
                                        width: 76,
                                        height: 76,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Container(
                                          width: 76,
                                          height: 76,
                                          color: theme.colorScheme.surfaceContainerHighest,
                                          child: const Icon(Icons.broken_image_outlined),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],

                  // Modifications alert
                  if (mods != null && mods.hasChanges) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFD97706).withAlpha(28),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFD97706).withAlpha(110)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.warning_amber_rounded, color: Color(0xFFD97706)),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'تم تعديل أصناف هذا الطلب — راجع الشارات الملونة بجانب الأصناف.',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Preparation Checklist
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'قائمة تجهيز الأصناف ($preparedCount / $totalItems)',
                                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              if (totalItems > 0)
                                TextButton(
                                  onPressed: () => widget.controller.toggleAllPrepared(order),
                                  child: Text(preparedCount >= totalItems ? 'إلغاء الكل' : 'تحديد الكل'),
                                ),
                            ],
                          ),
                          if (totalItems > 0) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: prepProgress,
                                minHeight: 7,
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                          if (_loadingItems)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 20),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else if (order.items.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Text('لا توجد أصناف مسجلة لهذا الطلب'),
                            )
                          else
                            ...order.items.map((item) {
                              final checked = widget.controller.isItemPrepared(order.id, item);
                              final mod = mods?.matchForItem(item);
                              return CheckboxListTile(
                                value: checked,
                                contentPadding: EdgeInsets.zero,
                                controlAffinity: ListTileControlAffinity.leading,
                                onChanged: (_) => widget.controller.togglePreparedItem(order.id, item),
                                title: Text(
                                  item.productName,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    decoration: checked ? TextDecoration.lineThrough : null,
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'الكمية: ${FinancialUtils.formatQuantity(item.quantity)} × ${FinancialUtils.formatAmount(item.unitPrice, suffix: '')} = ${FinancialUtils.formatAmount(item.lineTotal)}',
                                    ),
                                    if (item.variantLabel != null && item.variantLabel!.isNotEmpty)
                                      Text('المقاس/النوع: ${item.variantLabel}', style: theme.textTheme.bodySmall),
                                    if (item.note != null && item.note!.isNotEmpty)
                                      Text('ملاحظة: ${item.note}', style: theme.textTheme.bodySmall),
                                    if (mod != null)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Text(
                                          mod.type == 'added'
                                              ? '• صنف مضاف حديثاً'
                                              : mod.type == 'increased'
                                                  ? '• تمت زيادة الكمية'
                                                  : '• تم تقليل الكمية',
                                          style: const TextStyle(
                                            color: Color(0xFFD97706),
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            }),
                        ],
                      ),
                    ),
                  ),

                  // Financial breakdown card
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          _FinanceRow('إجمالي المنتجات', FinancialUtils.formatAmount(order.totalAmount)),
                          if (order.discount > 0)
                            _FinanceRow('الخصم', '- ${FinancialUtils.formatAmount(order.discount)}'),
                          if (order.deliveryFee > 0)
                            _FinanceRow(
                              'رسوم التوصيل (${order.deliveryFeePayment.isEmpty ? 'قياسي' : order.deliveryFeePayment})',
                              FinancialUtils.formatAmount(order.deliveryFee),
                            ),
                          _FinanceRow('طريقة الدفع', order.paymentMethod),
                          if (prepaid > 0)
                            _FinanceRow('المدفوع مسبقاً', FinancialUtils.formatAmount(prepaid)),
                          const Divider(height: 18),
                          _FinanceRow(
                            'المطلوب تحصيله من العميل',
                            FinancialUtils.formatAmount(due),
                            highlight: true,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (!isFinal)
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () async {
                          final updated = await DeliveryUpdateSheet.show(
                            context,
                            controller: widget.controller,
                            order: order,
                            initialStatus: 'تم التوصيل',
                          );
                          if (updated == true && context.mounted) {
                            Navigator.of(context).pop();
                          }
                        },
                        icon: const Icon(Icons.check_circle_outline),
                        label: const Text('تحديث حالة التوصيل والتحصيل'),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _FinanceRow extends StatelessWidget {
  final String label;
  final String value;
  final bool highlight;

  const _FinanceRow(this.label, this.value, {this.highlight = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: highlight
                ? theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)
                : theme.textTheme.bodyMedium,
          ),
          Text(
            value,
            style: highlight
                ? theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  )
                : theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
