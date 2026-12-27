import 'package:flutter/material.dart';
import '../models/driver_models.dart';
import '../services/driver_controller.dart';
import '../utils/financial_utils.dart';
import '../utils/text_link_utils.dart';

class ReturnsScreen extends StatelessWidget {
  final DriverController controller;

  const ReturnsScreen({super.key, required this.controller});

  Future<void> _confirmReturn(BuildContext context, ReturnRequest req) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('تأكيد استلام المرتجع #${req.id}'),
        content: Text(
          'هل تؤكد استلام أصناف المرتجع من العميل «${req.customerName}» للطلب #${req.orderId}؟',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('تأكيد الاستلام'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final res = await controller.confirmReturnRequest(req);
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
    final returns = controller.returnRequests;

    return RefreshIndicator(
      onRefresh: () => controller.refreshReturnRequests(),
      child: controller.isLoadingReturns && returns.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : returns.isEmpty
              ? ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: [
                    const SizedBox(height: 120),
                    Icon(Icons.assignment_return_outlined, size: 58, color: theme.colorScheme.outline),
                    const SizedBox(height: 12),
                    Text(
                      'لا توجد طلبات مرتجعات معلقة حالياً',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: returns.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final req = returns[index];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'مرتجع #${req.id} (طلب #${req.orderId})',
                                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: (req.hasPendingSync
                                            ? const Color(0xFFD97706)
                                            : const Color(0xFF9333EA))
                                        .withAlpha(28),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    req.hasPendingSync ? 'بانتظار المزامنة' : 'معلّق للاستلام',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: req.hasPendingSync
                                          ? const Color(0xFFD97706)
                                          : const Color(0xFF9333EA),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              req.customerName,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            if (req.customerAddress.isNotEmpty)
                              Text(
                                req.customerAddress,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            if (req.reason != null && req.reason!.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text('السبب: ${req.reason}', style: theme.textTheme.bodySmall),
                            ],
                            if (req.items.isNotEmpty) ...[
                              const Divider(height: 16),
                              ...req.items.map(
                                (it) => Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 2),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '• ${it.productName} (×${FinancialUtils.formatQuantity(it.quantity)})',
                                        ),
                                      ),
                                      Text(FinancialUtils.formatAmount(it.refundAmount)),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                            const Divider(height: 18),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'إجمالي المرتجع: ${FinancialUtils.formatAmount(req.totalRefund)}',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                if (req.returnFee > 0)
                                  Text(
                                    'رسوم: ${FinancialUtils.formatAmount(req.returnFee)}',
                                    style: TextStyle(
                                      color: theme.colorScheme.primary,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                if (req.customerPhone.isNotEmpty)
                                  IconButton.filledTonal(
                                    onPressed: () => TextLinkUtils.callPhone(req.customerPhone),
                                    icon: const Icon(Icons.call_rounded, size: 18),
                                  ),
                                if (req.customerPhone.isNotEmpty) ...[
                                  const SizedBox(width: 6),
                                  IconButton.filledTonal(
                                    onPressed: () => TextLinkUtils.openWhatsApp(req.customerPhone),
                                    icon: const Icon(Icons.chat_rounded, size: 18),
                                  ),
                                ],
                                const Spacer(),
                                FilledButton.icon(
                                  onPressed: req.hasPendingSync
                                      ? null
                                      : () => _confirmReturn(context, req),
                                  icon: const Icon(Icons.check_circle_outline, size: 18),
                                  label: Text(req.hasPendingSync ? 'محفوظ للمزامنة' : 'تأكيد الاستلام'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
