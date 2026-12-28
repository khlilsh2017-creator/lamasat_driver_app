import 'package:flutter/material.dart';
import '../services/driver_controller.dart';
import '../utils/financial_utils.dart';
import '../utils/text_link_utils.dart';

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
    final orders = widget.controller.allOrders;

    // Cloud-parity week & month comparisons
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final startOfWeek = todayStart.subtract(Duration(days: now.weekday % 7));
    final startOfLastWeek = startOfWeek.subtract(const Duration(days: 7));
    final startOfMonth = DateTime(now.year, now.month, 1);
    final startOfLastMonth = DateTime(now.year, now.month - 1, 1);

    int ordersThisWeek = 0, ordersLastWeek = 0;
    double feesThisWeek = 0, feesLastWeek = 0;
    int ordersThisMonth = 0, ordersLastMonth = 0;
    double feesThisMonth = 0, feesLastMonth = 0;

    // 7-day activity buckets
    final dailyCounts = List<int>.filled(7, 0);
    final statusCounts = <String, int>{};

    for (final o in orders) {
      statusCounts[o.status] = (statusCounts[o.status] ?? 0) + 1;
      final dt = TextLinkUtils.parseOrderDateTime(o.orderDate);
      if (dt == null) continue;
      final fee = o.deliveryFee;

      if (!dt.isBefore(startOfWeek)) {
        ordersThisWeek++;
        feesThisWeek += fee;
      } else if (!dt.isBefore(startOfLastWeek) && dt.isBefore(startOfWeek)) {
        ordersLastWeek++;
        feesLastWeek += fee;
      }

      if (!dt.isBefore(startOfMonth)) {
        ordersThisMonth++;
        feesThisMonth += fee;
      } else if (!dt.isBefore(startOfLastMonth) && dt.isBefore(startOfMonth)) {
        ordersLastMonth++;
        feesLastMonth += fee;
      }

      final dayDiff = todayStart.difference(DateTime(dt.year, dt.month, dt.day)).inDays;
      if (dayDiff >= 0 && dayDiff < 7) {
        dailyCounts[6 - dayDiff]++;
      }
    }

    double pctChange(num current, num previous) {
      if (previous == 0) return current > 0 ? 100.0 : 0.0;
      return ((current - previous) / previous) * 100.0;
    }

    final maxDaily = dailyCounts.fold<int>(1, (a, b) => a > b ? a : b);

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
          // Dark Gradient Hero Balance Card (Cloud Parity)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 14,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      account.balance < 0
                          ? '💰 مستحق لك عند المحل'
                          : '💰 الرصيد المستحق عليك للمحل',
                      style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w600),
                    ),
                    const Icon(Icons.insights_rounded, color: Color(0xFF38BDF8)),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  FinancialUtils.formatAmount(account.balance.abs()),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'آخر تسوية: ${account.lastSettlementDate != null && account.lastSettlementDate!.isNotEmpty ? TextLinkUtils.formatOrderDate(account.lastSettlementDate) : '--'}',
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),
          Text(
            '📈 مقارنة الأسبوع الحالي مع السابق',
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _ComparisonCard(
                  label: 'طلبات هذا الأسبوع',
                  value: '$ordersThisWeek',
                  previousText: 'السابق: $ordersLastWeek',
                  changePct: pctChange(ordersThisWeek, ordersLastWeek),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ComparisonCard(
                  label: 'رسوم هذا الأسبوع',
                  value: FinancialUtils.formatAmount(feesThisWeek),
                  previousText: 'السابق: ${FinancialUtils.formatAmount(feesLastWeek, suffix: '')}',
                  changePct: pctChange(feesThisWeek, feesLastWeek),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),
          Text(
            '🗓️ مقارنة الشهر الحالي مع السابق',
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _ComparisonCard(
                  label: 'طلبات هذا الشهر',
                  value: '$ordersThisMonth',
                  previousText: 'السابق: $ordersLastMonth',
                  changePct: pctChange(ordersThisMonth, ordersLastMonth),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ComparisonCard(
                  label: 'رسوم هذا الشهر',
                  value: FinancialUtils.formatAmount(feesThisMonth),
                  previousText: 'السابق: ${FinancialUtils.formatAmount(feesLastMonth, suffix: '')}',
                  changePct: pctChange(feesThisMonth, feesLastMonth),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),
          // 7-Day Activity Bar Chart
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '📊 نشاط آخر 7 أيام',
                    style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 115,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: List.generate(7, (idx) {
                        final dayDate = todayStart.subtract(Duration(days: 6 - idx));
                        final count = dailyCounts[idx];
                        final heightFactor = count / maxDaily;
                        return Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                '$count',
                                style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Flexible(
                                child: FractionallySizedBox(
                                  heightFactor: heightFactor.clamp(0.08, 1.0),
                                  child: Container(
                                    width: 22,
                                    decoration: BoxDecoration(
                                      color: idx == 6
                                          ? theme.colorScheme.primary
                                          : theme.colorScheme.primary.withAlpha(115),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${dayDate.day}/${dayDate.month}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontSize: 10,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),
          // Server Period Summary
          Text(
            '📋 ملخص السيرفر حسب الفترة',
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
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
          const SizedBox(height: 12),
          if (widget.controller.isLoadingSummary && summary == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(child: CircularProgressIndicator()),
            )
          else
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 1.5,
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

          if (statusCounts.isNotEmpty) ...[
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '🏷️ توزيع حالات الطلبات (${orders.length})',
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    ...statusCounts.entries.map((entry) {
                      final ratio = orders.isEmpty ? 0.0 : entry.value / orders.length;
                      final c = FinancialUtils.statusColor(entry.key);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(entry.key, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                                Text(
                                  '${entry.value} (${(ratio * 100).round()}%)',
                                  style: TextStyle(color: c, fontWeight: FontWeight.bold, fontSize: 12),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: ratio,
                                minHeight: 7,
                                color: c,
                                backgroundColor: c.withAlpha(32),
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
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}

class _ComparisonCard extends StatelessWidget {
  final String label;
  final String value;
  final String previousText;
  final double changePct;

  const _ComparisonCard({
    required this.label,
    required this.value,
    required this.previousText,
    required this.changePct,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUp = changePct >= 0;
    final badgeColor = isUp ? const Color(0xFF16A34A) : const Color(0xFFDC2626);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 6),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Text(
                    previousText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: badgeColor.withAlpha(24),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '${isUp ? '+' : ''}${changePct.toStringAsFixed(0)}%',
                    style: TextStyle(color: badgeColor, fontSize: 11, fontWeight: FontWeight.bold),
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
            Icon(icon, color: color, size: 24),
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
