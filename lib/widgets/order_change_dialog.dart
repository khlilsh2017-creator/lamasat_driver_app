import 'package:flutter/material.dart';
import '../screens/invoice_detail_sheet.dart';
import '../services/driver_controller.dart';
import '../services/order_diff_service.dart';

class OrderChangeDialog extends StatelessWidget {
  final DriverController controller;
  final OrderChangeAlert alert;

  const OrderChangeDialog({
    super.key,
    required this.controller,
    required this.alert,
  });

  static Future<void> show(
    BuildContext context, {
    required DriverController controller,
    required OrderChangeAlert alert,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => OrderChangeDialog(controller: controller, alert: alert),
    );
  }

  (IconData, Color) _styleFor(OrderChangeType type) {
    switch (type) {
      case OrderChangeType.newOrder:
        return (Icons.fiber_new_rounded, const Color(0xFF16A34A));
      case OrderChangeType.itemAdded:
        return (Icons.add_circle_rounded, const Color(0xFF16A34A));
      case OrderChangeType.itemRemoved:
        return (Icons.remove_circle_rounded, const Color(0xFFDC2626));
      case OrderChangeType.itemQtyIncreased:
        return (Icons.arrow_circle_up_rounded, const Color(0xFF2563EB));
      case OrderChangeType.itemQtyDecreased:
        return (Icons.arrow_circle_down_rounded, const Color(0xFFEA580C));
      case OrderChangeType.phoneChanged:
        return (Icons.phone_forwarded_rounded, const Color(0xFF7C3AED));
      case OrderChangeType.addressChanged:
        return (Icons.edit_location_alt_rounded, const Color(0xFF4F46E5));
      case OrderChangeType.deliveryFeeChanged:
        return (Icons.local_shipping_rounded, const Color(0xFFD97706));
      case OrderChangeType.totalChanged:
        return (Icons.payments_rounded, const Color(0xFF0D9488));
      case OrderChangeType.noteChanged:
        return (Icons.sticky_note_2_rounded, const Color(0xFF0284C7));
      case OrderChangeType.imagesChanged:
        return (Icons.photo_library_rounded, const Color(0xFF0EA5E9));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final headerColors = alert.isNewOrder
        ? const [Color(0xFF16A34A), Color(0xFF15803D)]
        : const [Color(0xFFD97706), Color(0xFFB45309)];

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: headerColors,
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: Colors.white.withAlpha(45),
                  foregroundColor: Colors.white,
                  child: Icon(
                    alert.isNewOrder
                        ? Icons.notifications_active_rounded
                        : Icons.warning_amber_rounded,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        alert.isNewOrder
                            ? 'طلب جديد #${alert.orderId}'
                            : 'تعديل على الطلب #${alert.orderId}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'العميل: ${alert.customerName}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 340),
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.all(14),
              itemCount: alert.changes.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (ctx, i) {
                final item = alert.changes[i];
                final (icon, color) = _styleFor(item.type);
                return Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: color.withAlpha(20),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: color.withAlpha(80)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, color: color, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: color,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              item.detail,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      InvoiceDetailSheet.show(
                        context,
                        controller: controller,
                        orderId: alert.orderId,
                      );
                    },
                    icon: const Icon(Icons.receipt_long_rounded, size: 18),
                    label: const Text('فتح الفاتورة'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('تم الاطلاع'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
