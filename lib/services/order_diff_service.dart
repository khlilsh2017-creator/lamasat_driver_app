import '../models/driver_models.dart';
import '../utils/financial_utils.dart';

enum OrderChangeType {
  newOrder,
  itemAdded,
  itemRemoved,
  itemQtyIncreased,
  itemQtyDecreased,
  phoneChanged,
  addressChanged,
  deliveryFeeChanged,
  totalChanged,
  noteChanged,
  imagesChanged,
}

class OrderChangeItem {
  final OrderChangeType type;
  final String title;
  final String detail;

  const OrderChangeItem({
    required this.type,
    required this.title,
    required this.detail,
  });

  String get shortSummary => '$title: $detail';
}

class OrderChangeAlert {
  final int orderId;
  final String customerName;
  final bool isNewOrder;
  final List<OrderChangeItem> changes;
  final DateTime detectedAt;

  const OrderChangeAlert({
    required this.orderId,
    required this.customerName,
    required this.isNewOrder,
    required this.changes,
    required this.detectedAt,
  });
}

class _AggItem {
  final String name;
  double qty;

  _AggItem(this.name, this.qty);
}

class OrderDiffService {
  /// Compares previous orders snapshot with incoming orders snapshot and returns
  /// detailed alerts for new active orders and any modifications to existing active orders.
  static List<OrderChangeAlert> detectChanges({
    required List<DriverOrder> previous,
    required List<DriverOrder> incoming,
  }) {
    final prevMap = <int, DriverOrder>{
      for (final o in previous) o.id: o,
    };

    final alerts = <OrderChangeAlert>[];
    final now = DateTime.now();

    for (final curr in incoming) {
      if (!FinancialUtils.isActivePendingOrder(curr)) continue;

      final prev = prevMap[curr.id];
      if (prev == null) {
        final due = FinancialUtils.getOrderDueAmount(curr);
        final itemsCount = curr.items.length;
        final parts = <String>[
          if (curr.customerAddress.trim().isNotEmpty) curr.customerAddress.trim(),
          if (itemsCount > 0) '$itemsCount أصناف',
          'المستحق: ${FinancialUtils.formatAmount(due)}',
        ];
        alerts.add(
          OrderChangeAlert(
            orderId: curr.id,
            customerName: curr.customerName,
            isNewOrder: true,
            changes: [
              OrderChangeItem(
                type: OrderChangeType.newOrder,
                title: 'طلب توصيل جديد مسند إليك',
                detail: parts.join(' • '),
              ),
            ],
            detectedAt: now,
          ),
        );
        continue;
      }

      final changes = <OrderChangeItem>[];

      // 1. Items comparison (added, removed, qty increased, qty decreased)
      if (prev.items.isNotEmpty || curr.items.isNotEmpty) {
        final prevItems = _aggregateItems(prev.items);
        final currItems = _aggregateItems(curr.items);

        for (final entry in currItems.entries) {
          final oldItem = prevItems[entry.key];
          if (oldItem == null) {
            changes.add(
              OrderChangeItem(
                type: OrderChangeType.itemAdded,
                title: 'تمت إضافة صنف جديد',
                detail: '${entry.value.name} (الكمية: ${FinancialUtils.formatQuantity(entry.value.qty)})',
              ),
            );
          } else if ((entry.value.qty - oldItem.qty).abs() >= 0.001) {
            if (entry.value.qty > oldItem.qty) {
              changes.add(
                OrderChangeItem(
                  type: OrderChangeType.itemQtyIncreased,
                  title: 'زيادة كمية صنف',
                  detail:
                      '${entry.value.name}: من ${FinancialUtils.formatQuantity(oldItem.qty)} إلى ${FinancialUtils.formatQuantity(entry.value.qty)}',
                ),
              );
            } else {
              changes.add(
                OrderChangeItem(
                  type: OrderChangeType.itemQtyDecreased,
                  title: 'نقص كمية صنف',
                  detail:
                      '${entry.value.name}: من ${FinancialUtils.formatQuantity(oldItem.qty)} إلى ${FinancialUtils.formatQuantity(entry.value.qty)}',
                ),
              );
            }
          }
        }

        for (final entry in prevItems.entries) {
          if (!currItems.containsKey(entry.key)) {
            changes.add(
              OrderChangeItem(
                type: OrderChangeType.itemRemoved,
                title: 'تم حذف صنف من الطلب',
                detail: '${entry.value.name} (كانت الكمية: ${FinancialUtils.formatQuantity(entry.value.qty)})',
              ),
            );
          }
        }
      } else {
        // Fallback: server order_modifications changed while items weren't embedded
        final prevModStr = prev.orderModificationsRaw?.toString() ?? '';
        final currModStr = curr.orderModificationsRaw?.toString() ?? '';
        final mods = curr.modifications;
        if (mods != null && mods.hasChanges && currModStr != prevModStr) {
          for (final m in mods.added) {
            changes.add(OrderChangeItem(
              type: OrderChangeType.itemAdded,
              title: 'تمت إضافة صنف جديد',
              detail: '${m.productName} (${FinancialUtils.formatQuantity(m.newQty ?? 1)})',
            ));
          }
          for (final m in mods.increased) {
            changes.add(OrderChangeItem(
              type: OrderChangeType.itemQtyIncreased,
              title: 'زيادة كمية صنف',
              detail:
                  '${m.productName}: من ${FinancialUtils.formatQuantity(m.oldQty ?? 0)} إلى ${FinancialUtils.formatQuantity(m.newQty ?? 0)}',
            ));
          }
          for (final m in mods.decreased) {
            changes.add(OrderChangeItem(
              type: OrderChangeType.itemQtyDecreased,
              title: 'نقص كمية صنف',
              detail:
                  '${m.productName}: من ${FinancialUtils.formatQuantity(m.oldQty ?? 0)} إلى ${FinancialUtils.formatQuantity(m.newQty ?? 0)}',
            ));
          }
          for (final m in mods.removed) {
            changes.add(OrderChangeItem(
              type: OrderChangeType.itemRemoved,
              title: 'تم حذف صنف من الطلب',
              detail: m.productName,
            ));
          }
        }
      }

      // 2. Customer phone changed
      final oldPhone = prev.customerPhone.trim();
      final newPhone = curr.customerPhone.trim();
      if (oldPhone != newPhone && newPhone.isNotEmpty) {
        changes.add(
          OrderChangeItem(
            type: OrderChangeType.phoneChanged,
            title: 'تم تعديل رقم العميل',
            detail: oldPhone.isEmpty ? 'الرقم الجديد: $newPhone' : 'من $oldPhone إلى $newPhone',
          ),
        );
      }

      // 3. Customer address changed
      final oldAddr = prev.customerAddress.trim();
      final newAddr = curr.customerAddress.trim();
      if (oldAddr != newAddr && newAddr.isNotEmpty) {
        changes.add(
          OrderChangeItem(
            type: OrderChangeType.addressChanged,
            title: 'تم تعديل عنوان العميل',
            detail: 'العنوان الجديد: $newAddr',
          ),
        );
      }

      // 4. Delivery fee changed
      if ((prev.deliveryFee - curr.deliveryFee).abs() >= 0.5) {
        changes.add(
          OrderChangeItem(
            type: OrderChangeType.deliveryFeeChanged,
            title: 'تعديل رسوم التوصيل',
            detail:
                'من ${FinancialUtils.formatAmount(prev.deliveryFee)} إلى ${FinancialUtils.formatAmount(curr.deliveryFee)}',
          ),
        );
      }

      // 5. Total / Due amount changed
      final oldDue = FinancialUtils.getOrderDueAmount(prev);
      final newDue = FinancialUtils.getOrderDueAmount(curr);
      if ((oldDue - newDue).abs() >= 0.5) {
        changes.add(
          OrderChangeItem(
            type: OrderChangeType.totalChanged,
            title: 'تعديل المبلغ المستحق',
            detail: 'من ${FinancialUtils.formatAmount(oldDue)} إلى ${FinancialUtils.formatAmount(newDue)}',
          ),
        );
      }

      // 6. Order note changed
      final oldNote = (prev.orderNote ?? '').trim();
      final newNote = (curr.orderNote ?? '').trim();
      if (oldNote != newNote && newNote.isNotEmpty) {
        changes.add(
          OrderChangeItem(
            type: OrderChangeType.noteChanged,
            title: 'تحديث ملاحظة الطلب',
            detail: newNote,
          ),
        );
      }

      // 7. Order images changed
      if (prev.orderImages.length != curr.orderImages.length && curr.orderImages.isNotEmpty) {
        changes.add(
          OrderChangeItem(
            type: OrderChangeType.imagesChanged,
            title: 'تحديث صور الموديلات والألوان',
            detail: 'أصبح عدد الصور المرفقة: ${curr.orderImages.length}',
          ),
        );
      }

      if (changes.isNotEmpty) {
        alerts.add(
          OrderChangeAlert(
            orderId: curr.id,
            customerName: curr.customerName,
            isNewOrder: false,
            changes: changes,
            detectedAt: now,
          ),
        );
      }
    }

    return alerts;
  }

  static Map<String, _AggItem> _aggregateItems(List<OrderItem> items) {
    final map = <String, _AggItem>{};
    for (final item in items) {
      final key = item.productId != null
          ? 'p_${item.productId}_${item.variantId ?? 0}'
          : 'n_${item.productName.trim().toLowerCase()}_${item.variantLabel ?? ''}';
      final label = (item.variantLabel != null && item.variantLabel!.trim().isNotEmpty)
          ? '${item.productName} (${item.variantLabel})'
          : item.productName;
      final existing = map[key];
      if (existing != null) {
        existing.qty += item.quantity;
      } else {
        map[key] = _AggItem(label, item.quantity);
      }
    }
    return map;
  }
}
