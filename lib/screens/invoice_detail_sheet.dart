import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/display_settings.dart';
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


  String _buildShareableInvoiceText(DriverOrder order) {
    final due = FinancialUtils.getOrderDueAmount(order);
    final lines = <String>[
      'فاتورة #${order.id} — ${order.customerName}',
      if (order.customerPhone.trim().isNotEmpty) 'الهاتف: ${order.customerPhone.trim()}',
      if (order.customerAddress.trim().isNotEmpty) 'العنوان: ${order.customerAddress.trim()}',
      '--- الأصناف (${order.items.length}) ---',
      for (final item in order.items)
        '• ${item.displayNameWithVariant} × ${FinancialUtils.formatQuantity(item.quantity)}'
            '${(item.note != null && item.note!.trim().isNotEmpty) ? ' (${item.note!.trim()})' : ''}',
      'المطلوب تحصيله: ${FinancialUtils.formatAmount(due)}',
    ];
    return lines.join('\n');
  }

  Future<void> _copyInvoiceChecklist(BuildContext context, DriverOrder order) async {
    await Clipboard.setData(ClipboardData(text: _buildShareableInvoiceText(order)));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('تم نسخ تفاصيل الفاتورة وقائمة التجهيز'),
        behavior: SnackBarBehavior.floating,
        duration: Duration(seconds: 2),
      ),
    );
  }

  Widget _buildItemsTable(BuildContext context, DriverOrder order, OrderModifications? mods) {
    final theme = Theme.of(context);
    return Table(
      border: TableBorder.all(
        color: theme.colorScheme.outlineVariant,
        borderRadius: BorderRadius.circular(10),
      ),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      columnWidths: const {
        0: FlexColumnWidth(3.3),
        1: FlexColumnWidth(1.1),
        2: FlexColumnWidth(1.6),
        3: FlexColumnWidth(2.0),
      },
      children: [
        TableRow(
          decoration: BoxDecoration(color: theme.colorScheme.primary.withAlpha(28)),
          children: const [
            Padding(
              padding: EdgeInsets.all(7),
              child: Text('اسم الصنف', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ),
            Padding(
              padding: EdgeInsets.all(7),
              child: Text('العدد', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ),
            Padding(
              padding: EdgeInsets.all(7),
              child: Text('الإجمالي', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ),
            Padding(
              padding: EdgeInsets.all(7),
              child: Text('الملاحظة', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ),
          ],
        ),
        ...order.items.map((item) {
          final checked = widget.controller.isItemPrepared(order.id, item);
          final mod = mods?.matchForItem(item);
          final noteStr = [
            if (item.note != null && item.note!.trim().isNotEmpty) item.note!.trim(),
            if (mod != null)
              mod.type == 'added'
                  ? 'مضاف'
                  : mod.type == 'increased'
                      ? 'زيادة'
                      : 'إنقاص',
          ].join(' • ');

          return TableRow(
            decoration: checked ? BoxDecoration(color: const Color(0xFF16A34A).withAlpha(20)) : null,
            children: [
              InkWell(
                onTap: () => widget.controller.togglePreparedItem(order.id, item),
                child: Padding(
                  padding: const EdgeInsets.all(7),
                  child: Row(
                    children: [
                      Icon(
                        checked ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                        size: 18,
                        color: checked ? const Color(0xFF16A34A) : theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              item.productName,
                              style: TextStyle(
                                fontSize: 12.5,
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
                padding: const EdgeInsets.all(6),
                child: Text(
                  FinancialUtils.formatQuantity(item.quantity),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.bold, color: theme.colorScheme.primary),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(6),
                child: Text(
                  FinancialUtils.formatAmount(item.lineTotal, suffix: ''),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(6),
                child: Text(
                  noteStr.isEmpty ? '-' : noteStr,
                  style: TextStyle(
                    fontSize: 11.5,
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
        final settings = widget.controller.displaySettings;
        final due = FinancialUtils.getOrderDueAmount(order);
        final prepaid = FinancialUtils.getOrderPrepaidAmount(order);
        final statusColor = FinancialUtils.statusColor(order.status);
        final isFinal = FinancialUtils.isFinalStatus(order.status);

        final preparedCount = widget.controller.getPreparedCount(order);
        final totalItems = order.items.length;
        final prepProgress = totalItems > 0 ? preparedCount / totalItems : 0.0;
        final mods = order.modifications;
        final deliveryTime = settings.showDeliveryTimeBadge
            ? DeliveryTimeUtils.detectForOrder(order)
            : null;

        final phones = TextLinkUtils.splitPhones(order.customerPhone);
        final noteUrls = TextLinkUtils.extractAllUrls(order.orderNote);
        final cleanNote = TextLinkUtils.stripUrls(order.orderNote);
        final driverNote = (order.deliveryNotes ?? '').trim();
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
                    tooltip: 'نسخ قائمة التجهيز والفاتورة',
                    onPressed: () => _copyInvoiceChecklist(context, order),
                    icon: const Icon(Icons.copy_all_rounded),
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
                          if (phones.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: phones.map((p) {
                                return ActionChip(
                                  avatar: const Icon(Icons.copy_rounded, size: 15),
                                  label: Text(p, textDirection: TextDirection.ltr),
                                  onPressed: () => TextLinkUtils.copyPhone(context, p),
                                );
                              }).toList(),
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
                              for (final p in phones) ...[
                                FilledButton.tonalIcon(
                                  onPressed: () => TextLinkUtils.callPhone(p),
                                  icon: const Icon(Icons.call_rounded, size: 18),
                                  label: Text(phones.length > 1 ? p : 'اتصال'),
                                ),
                                FilledButton.tonalIcon(
                                  onPressed: () => TextLinkUtils.openWhatsApp(
                                    p,
                                    message: 'مرحباً ${order.customerName}، معك مندوب التوصيل من لمسات منزلية بخصوص الطلب #${order.id}',
                                  ),
                                  icon: const Icon(Icons.chat_rounded, size: 18),
                                  label: const Text('واتساب'),
                                ),
                                if (settings.showSmsButton)
                                  FilledButton.tonalIcon(
                                    onPressed: () => TextLinkUtils.sendSms(
                                      p,
                                      message: 'مرحباً ${order.customerName}، معك مندوب لمسات منزلية بخصوص الطلب #${order.id}',
                                    ),
                                    icon: const Icon(Icons.sms_outlined, size: 18),
                                    label: const Text('SMS'),
                                  ),
                              ],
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

                  // Driver's note card + quick edit
                  const SizedBox(height: 12),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.edit_note_rounded, color: Color(0xFF4F46E5)),
                      title: const Text('ملاحظة المندوب للإدارة', style: TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text(
                        driverNote.isEmpty
                            ? 'اضغط لإضافة ملاحظة قبل الإتمام (مثلاً: نقص صنف أو تعديل)'
                            : driverNote,
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => AddNoteSheet.show(
                        context,
                        controller: widget.controller,
                        order: order,
                      ),
                    ),
                  ),

                  if (order.orderImages.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: OrderImagesStrip(
                          images: order.orderImages,
                          activeBaseUrl: widget.controller.apiClient.activeBaseUrl,
                          thumbSize: 64,
                        ),
                      ),
                    ),
                  ],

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

                  // Preparation Checklist (Table or List)
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'قائمة تجهيز الأصناف ($preparedCount / $totalItems)',
                                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                                ),
                              ),
                              IconButton(
                                tooltip: settings.itemsViewMode == ItemsViewMode.table
                                    ? 'عرض كقائمة'
                                    : 'عرض كجدول',
                                onPressed: () => widget.controller.updateDisplaySettings(
                                  settings.copyWith(
                                    itemsViewMode: settings.itemsViewMode == ItemsViewMode.table
                                        ? ItemsViewMode.list
                                        : ItemsViewMode.table,
                                  ),
                                ),
                                icon: Icon(
                                  settings.itemsViewMode == ItemsViewMode.table
                                      ? Icons.view_list_rounded
                                      : Icons.table_chart_outlined,
                                  size: 20,
                                ),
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
                              child: LinearProgressIndicator(value: prepProgress, minHeight: 7),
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
                          else if (settings.itemsViewMode == ItemsViewMode.table)
                            _buildItemsTable(context, order, mods)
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
                                    if (item.hasVariantLabel || item.isFullSet)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4, bottom: 2),
                                        child: ItemVariantBadge(item: item),
                                      ),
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
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF16A34A)),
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
                        onPressed: () async {
                          final updated = await DeliveryUpdateSheet.show(
                            context,
                            controller: widget.controller,
                            order: order,
                            initialStatus: 'فشل',
                          );
                          if (updated == true && context.mounted) {
                            Navigator.of(context).pop();
                          }
                        },
                        icon: const Icon(Icons.cancel_outlined),
                        label: const Text('فشل التوصيل'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'إضافة ملاحظة للطلب',
                      onPressed: () => AddNoteSheet.show(
                        context,
                        controller: widget.controller,
                        order: order,
                      ),
                      icon: const Icon(Icons.edit_note_rounded, size: 22),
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
