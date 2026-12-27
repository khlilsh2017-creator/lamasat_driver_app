import 'package:flutter/material.dart';
import '../services/driver_controller.dart';
import '../utils/financial_utils.dart';

class StatsScreen extends StatefulWidget {
  final DriverController controller;

  const StatsScreen({super.key, required this.controller});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  String _selectedPeriod = 'week';

  static const List<({String value, String label})> _periods = [
    (value: 'day', label: 'اليوم'),
    (value: 'last2days', label: 'آخر يومين'),
    (value: 'week', label: '7 أيام'),
    (value: 'month', label: '30 يوم'),
    (value: 'all', label: 'الكل'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.controller.fetchSummary(_selectedPeriod);
    });
  }

  Future<void> _changePeriod(String period) async {
    setState(() => _selectedPeriod = period);
    await widget.controller.fetchSummary(period);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = widget.controller.summaryFor(_selectedPeriod);
    final account = widget.controller.account;

    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([
          widget.controller.fetchSummary(_selectedPeriod),
          widget.controller.refreshOrders(silent: true),
        ]);
      },
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: theme.colorScheme.primaryContainer.withAlpha(115),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'الرصيد الحالي للمندوب',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    FinancialUtils.formatAmount(account.balance),
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                  if (account.lastSettlementDate != null && account.lastSettlementDate!.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      'آخر تسوية: ${account.lastSettlementDate}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _periods.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final p = _periods[i];
                return ChoiceChip(
                  label: Text(p.label),
                  selected: _selectedPeriod == p.value,
                  onSelected: (_) => _changePeriod(p.value),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          if (widget.controller.isLoadingSummary && summary == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.35,
              children: [
                _KpiCard(
                  icon: Icons.check_circle_outline,
                  color: const Color(0xFF16A34A),
                  label: 'الطلبات المسلمة',
                  value: '${summary?.ordersCount ?? account.totalDeliveries}',
                ),
                _KpiCard(
                  icon: Icons.local_shipping_outlined,
                  color: const Color(0xFF0D9488),
                  label: 'إجمالي رسوم التوصيل',
                  value: FinancialUtils.formatAmount(summary?.totalFees ?? account.totalFees),
                ),
                _KpiCard(
                  icon: Icons.payments_outlined,
                  color: const Color(0xFF2563EB),
                  label: 'المبالغ المحصّلة',
                  value: FinancialUtils.formatAmount(summary?.totalCollected ?? account.totalCollected),
                ),
                _KpiCard(
                  icon: Icons.pending_actions_rounded,
                  color: const Color(0xFFD97706),
                  label: 'طلبات نشطة حالياً',
                  value: '${widget.controller.activePendingOrdersCount}',
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  const _KpiCard({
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
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(icon, color: color, size: 26),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
