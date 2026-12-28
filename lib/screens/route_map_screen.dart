import 'package:flutter/material.dart';
import '../models/driver_models.dart';
import '../services/driver_controller.dart';
import '../services/route_optimizer_service.dart';
import '../utils/delivery_time_utils.dart';
import '../utils/financial_utils.dart';
import '../widgets/delivery_time_badge.dart';
import '../utils/text_link_utils.dart';
import 'delivery_update_sheet.dart';
import 'invoice_detail_sheet.dart';

class RouteMapScreen extends StatefulWidget {
  final DriverController controller;

  const RouteMapScreen({super.key, required this.controller});

  @override
  State<RouteMapScreen> createState() => _RouteMapScreenState();
}

class _RouteMapScreenState extends State<RouteMapScreen> {
  bool _loading = true;
  bool _searchingOnline = false;
  late String _selectedPeriod;
  RoutePlanResult? _plan;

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
        ? 'today'
        : widget.controller.periodFilter;
    _buildRoute();
  }

  List<DriverOrder> _getActiveOrders() {
    return widget.controller
        .activeOrdersForPeriod(_selectedPeriod)
        .where((o) => !FinancialUtils.isDeliveredStatus(o.status) && !FinancialUtils.isFinalStatus(o.status))
        .toList();
  }

  String _periodLabel(String key) {
    for (final opt in _periodOptions) {
      if (opt.$1 == key) return opt.$2;
    }
    return 'اليوم';
  }

  Future<void> _buildRoute({bool useNominatim = false}) async {
    if (mounted) {
      setState(() {
        if (useNominatim) {
          _searchingOnline = true;
        } else {
          _loading = true;
        }
      });
    }

    final active = _getActiveOrders();
    final result = await RouteOptimizerService.buildOptimizedRoute(
      orders: active,
      resolveShortLinksOnline: true,
      useNominatimForUnknown: useNominatim,
    );

    if (mounted) {
      setState(() {
        _plan = result;
        _loading = false;
        _searchingOnline = false;
      });
    }
  }

  Future<void> _openBatchInGoogleMaps(List<ResolvedOrderStop> batch, DriverGpsResult origin) async {
    final url = RouteOptimizerService.buildGoogleMapsMultiStopUrl(
      originLat: origin.lat,
      originLng: origin.lng,
      stops: batch,
    );
    if (url.isNotEmpty) {
      await TextLinkUtils.openExternalUrl(url);
    }
  }

  Future<void> _openSingleStopMap(ResolvedOrderStop stop) async {
    final url = stop.mapUrl;
    if (url != null && url.isNotEmpty) {
      await TextLinkUtils.openExternalUrl(url);
    } else if (stop.hasLocation) {
      await TextLinkUtils.openExternalUrl(
        'https://www.google.com/maps/search/?api=1&query=${stop.lat},${stop.lng}',
      );
    }
  }

  Widget _buildAccuracyBadge(ResolvedOrderStop stop) {
    switch (stop.accuracy) {
      case LocationAccuracyLevel.exact:
        return _MiniBadge(
          label: '📍 دقيق',
          color: const Color(0xFF16A34A),
        );
      case LocationAccuracyLevel.approximate:
        return _MiniBadge(
          label: '🗺️ تقريبي: ${stop.matchedLabel ?? ''}',
          color: const Color(0xFF2563EB),
        );
      case LocationAccuracyLevel.nominatim:
        return _MiniBadge(
          label: '🌐 خرائط: ${stop.matchedLabel ?? ''}',
          color: const Color(0xFF7C3AED),
        );
      case LocationAccuracyLevel.unknown:
        return const _MiniBadge(
          label: '⚠️ يحتاج مراجعة',
          color: Color(0xFFD97706),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plan = _plan;

    return Scaffold(
      appBar: AppBar(
        title: const Text('مسار اليوم على الخريطة'),
        actions: [
          IconButton(
            tooltip: 'تحديث الموقع وإعادة الترتيب',
            onPressed: _loading ? null : () => _buildRoute(),
            icon: const Icon(Icons.my_location_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 14),
                  Text('جاري تحليل العناوين وترتيب أقصر مسار...'),
                ],
              ),
            )
          : plan == null || (plan.orderedStops.isEmpty && plan.unlocatedStops.isEmpty)
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.route_rounded, size: 64, color: theme.colorScheme.primary),
                        const SizedBox(height: 12),
                        _buildPeriodBar(context),
                        const SizedBox(height: 16),
                        Text(
                          'لا توجد طلبات غير موصلة في فترة (${_periodLabel(_selectedPeriod)})',
                          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'الطلبات الموصلة مستبعدة تلقائياً من المسار. يمكنك تغيير الفترة من الأعلى.',
                          style: theme.textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => _buildRoute(),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
                    children: [
                      _buildPeriodBar(context),
                      const SizedBox(height: 10),
                      _buildSummaryCard(context, plan),
                      const SizedBox(height: 12),

                      // Multi-stop Google Maps navigation buttons (batches of 9)
                      if (plan.orderedStops.isNotEmpty) ...[
                        _buildNavigationButtons(context, plan),
                        const SizedBox(height: 14),
                      ],

                      // Ordered Stops List
                      if (plan.orderedStops.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8, right: 4),
                          child: Text(
                            'خط السير المقترح من الأقرب للأبعد (${plan.orderedStops.length})',
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                        for (var i = 0; i < plan.orderedStops.length; i++)
                          _buildStopCard(context, plan.orderedStops[i], stepNumber: i + 1),
                      ],

                      // Unlocated Stops Section
                      if (plan.unlocatedStops.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'عناوين تحتاج مراجعة (${plan.unlocatedStops.length})',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFFD97706),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _searchingOnline ? null : () => _buildRoute(useNominatim: true),
                              icon: _searchingOnline
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
                                  : const Icon(Icons.travel_explore_rounded, size: 17),
                              label: Text(_searchingOnline ? 'جاري البحث...' : 'بحث بالإنترنت'),
                            ),
                          ],
                        ),
                        for (final stop in plan.unlocatedStops)
                          _buildStopCard(context, stop, stepNumber: null),
                      ],
                    ],
                  ),
                ),
    );
  }

  Widget _buildPeriodBar(BuildContext context) {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _periodOptions.length,
        separatorBuilder: (_, __) => const SizedBox(width: 6),
        itemBuilder: (ctx, i) {
          final opt = _periodOptions[i];
          final selected = _selectedPeriod == opt.$1;
          return ChoiceChip(
            label: Text(opt.$2, style: const TextStyle(fontSize: 12.5)),
            selected: selected,
            visualDensity: VisualDensity.compact,
            onSelected: (v) {
              if (!v || selected) return;
              setState(() => _selectedPeriod = opt.$1);
              _buildRoute();
            },
          );
        },
      ),
    );
  }

  Widget _buildSummaryCard(BuildContext context, RoutePlanResult plan) {
    final theme = Theme.of(context);
    final exactCount = plan.orderedStops.where((s) => s.accuracy == LocationAccuracyLevel.exact).length;
    final approxCount = plan.orderedStops.length - exactCount;
    final unknownCount = plan.unlocatedStops.length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  plan.origin.isRealGps ? Icons.gps_fixed_rounded : Icons.gps_not_fixed_rounded,
                  size: 18,
                  color: plan.origin.isRealGps ? const Color(0xFF16A34A) : const Color(0xFFD97706),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    plan.origin.statusMessage,
                    style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _MiniBadge(label: '📍 دقيق: $exactCount', color: const Color(0xFF16A34A)),
                _MiniBadge(label: '🗺️ تقريبي: $approxCount', color: const Color(0xFF2563EB)),
                if (unknownCount > 0)
                  _MiniBadge(label: '⚠️ غير محدد: $unknownCount', color: const Color(0xFFD97706)),
                if (plan.orderedStops.isNotEmpty)
                  _MiniBadge(
                    label: '🛣️ المسافة التقديرية: ${plan.totalDistanceKm.toStringAsFixed(1)} كم',
                    color: const Color(0xFF4F46E5),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'الفترة: ${_periodLabel(_selectedPeriod)} • الطلبات الموصلة مستبعدة تلقائياً من المسار',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontSize: 11.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavigationButtons(BuildContext context, RoutePlanResult plan) {
    final stops = plan.orderedStops;
    final batches = <List<ResolvedOrderStop>>[];
    for (var i = 0; i < stops.length; i += 9) {
      batches.add(stops.sublist(i, (i + 9 > stops.length) ? stops.length : i + 9));
    }

    if (batches.length == 1) {
      return SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF2563EB),
            padding: const EdgeInsets.symmetric(vertical: 13),
          ),
          onPressed: () => _openBatchInGoogleMaps(batches.first, plan.origin),
          icon: const Icon(Icons.navigation_rounded),
          label: Text('ابدأ الملاحة للمسار كامل في خرائط جوجل (${stops.length} محطات)'),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var b = 0; b < batches.length; b++) ...[
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: b == 0 ? const Color(0xFF2563EB) : const Color(0xFF4F46E5),
              padding: const EdgeInsets.symmetric(vertical: 11),
            ),
            onPressed: () => _openBatchInGoogleMaps(batches[b], plan.origin),
            icon: const Icon(Icons.navigation_rounded, size: 18),
            label: Text(
              'فتح المسار في خرائط جوجل — الدفعة ${b + 1} (محطة ${b * 9 + 1} إلى ${b * 9 + batches[b].length})',
            ),
          ),
          if (b < batches.length - 1) const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _buildStopCard(
    BuildContext context,
    ResolvedOrderStop stop, {
    required int? stepNumber,
  }) {
    final theme = Theme.of(context);
    final order = stop.order;
    final due = FinancialUtils.getOrderDueAmount(order);
    final phones = TextLinkUtils.splitPhones(order.customerPhone);
    final deliveryTime = widget.controller.displaySettings.showDeliveryTimeBadge
        ? DeliveryTimeUtils.detectForOrder(order)
        : null;
    final primaryPhone = phones.isNotEmpty ? phones.first : '';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => InvoiceDetailSheet.show(
          context,
          controller: widget.controller,
          orderId: order.id,
        ),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 15,
                    backgroundColor: stepNumber != null
                        ? theme.colorScheme.primary
                        : const Color(0xFFD97706),
                    foregroundColor: Colors.white,
                    child: Text(
                      stepNumber != null ? '$stepNumber' : '؟',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${order.customerName} (#${order.id})',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              FinancialUtils.formatAmount(due),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: due > 0 ? const Color(0xFF16A34A) : theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _buildAccuracyBadge(stop),
                            if (deliveryTime != null)
                              DeliveryTimeBadge(info: deliveryTime, compact: true),
                            if (stop.distanceFromDriverKm != null)
                              _MiniBadge(
                                label: 'يبعد ${stop.distanceFromDriverKm!.toStringAsFixed(1)} كم',
                                color: theme.colorScheme.secondary,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (order.customerAddress.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  order.customerAddress,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (stop.hasLocation || (stop.mapUrl != null && stop.mapUrl!.isNotEmpty))
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      ),
                      onPressed: () => _openSingleStopMap(stop),
                      icon: const Icon(Icons.map_rounded, size: 16),
                      label: const Text('خريطة', style: TextStyle(fontSize: 12)),
                    ),
                  if (primaryPhone.isNotEmpty) ...[
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      ),
                      onPressed: () => TextLinkUtils.callPhone(primaryPhone),
                      icon: const Icon(Icons.call_rounded, size: 15),
                      label: const Text('اتصال', style: TextStyle(fontSize: 12)),
                    ),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      ),
                      onPressed: () => TextLinkUtils.openWhatsApp(
                        primaryPhone,
                        message: 'مرحباً ${order.customerName}، معك مندوب التوصيل من لمسات منزلية بخصوص الطلب #${order.id}',
                      ),
                      icon: const Icon(Icons.chat_rounded, size: 15),
                      label: const Text('واتس', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A),
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    ),
                    onPressed: () async {
                      await DeliveryUpdateSheet.show(
                        context,
                        controller: widget.controller,
                        order: order,
                        initialStatus: 'تم التوصيل',
                      );
                      if (mounted) _buildRoute();
                    },
                    icon: const Icon(Icons.check_circle_outline, size: 15),
                    label: const Text('تم التوصيل', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(24),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withAlpha(80)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}
