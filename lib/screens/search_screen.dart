import 'package:flutter/material.dart';
import '../services/driver_controller.dart';
import '../utils/financial_utils.dart';
import 'invoice_detail_sheet.dart';

class SearchScreen extends StatefulWidget {
  final DriverController controller;

  const SearchScreen({super.key, required this.controller});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _queryCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final q = _query.trim().toLowerCase();
    final results = q.isEmpty
        ? widget.controller.allOrders.take(25).toList()
        : widget.controller.allOrders.where((o) {
            if (o.id.toString().contains(q)) return true;
            if ((o.orderNumber ?? '').toLowerCase().contains(q)) return true;
            if (o.customerName.toLowerCase().contains(q)) return true;
            if (o.customerPhone.toLowerCase().contains(q)) return true;
            if (o.customerAddress.toLowerCase().contains(q)) return true;
            if (o.items.any((i) => i.productName.toLowerCase().contains(q) || i.variantBadgeText.toLowerCase().contains(q))) return true;
            return false;
          }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _queryCtrl,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'ابحث برقم الطلب، اسم العميل، الهاتف، العنوان، أو صنف...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded),
                      onPressed: () {
                        _queryCtrl.clear();
                        setState(() => _query = '');
                      },
                    )
                  : null,
            ),
          ),
        ),
        Expanded(
          child: results.isEmpty
              ? Center(
                  child: Text(
                    'لا توجد نتائج مطابقة للبحث',
                    style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                  itemCount: results.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final order = results[index];
                    final due = FinancialUtils.getOrderDueAmount(order);
                    final color = FinancialUtils.statusColor(order.status);
                    return Card(
                      child: ListTile(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        onTap: () => InvoiceDetailSheet.show(
                          context,
                          controller: widget.controller,
                          orderId: order.id,
                        ),
                        title: Row(
                          children: [
                            Text(
                              '#${order.id} — ${order.customerName}',
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (order.customerPhone.isNotEmpty)
                              Text(order.customerPhone, textDirection: TextDirection.ltr),
                            if (order.customerAddress.isNotEmpty)
                              Text(order.customerAddress, maxLines: 1, overflow: TextOverflow.ellipsis),
                          ],
                        ),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              FinancialUtils.formatAmount(due),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              order.status,
                              style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
