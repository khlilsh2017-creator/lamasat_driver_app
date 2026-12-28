import 'package:flutter/material.dart';
import '../models/display_settings.dart';
import '../services/driver_controller.dart';

class DisplaySettingsScreen extends StatelessWidget {
  final DriverController controller;

  const DisplaySettingsScreen({super.key, required this.controller});

  static Future<void> open(BuildContext context, DriverController controller) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DisplaySettingsScreen(controller: controller),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final s = controller.displaySettings;
        final theme = Theme.of(context);

        return Scaffold(
          appBar: AppBar(
            title: const Text('تخصيص العرض والواجهة', style: TextStyle(fontWeight: FontWeight.bold)),
            actions: [
              TextButton.icon(
                onPressed: () async {
                  await controller.resetDisplaySettings();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تمت استعادة الإعدادات الافتراضية')),
                  );
                },
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: const Text('افتراضي'),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // 1. Theme & Accent
              _SectionTitle(icon: Icons.palette_outlined, title: 'المظهر والألوان وحجم الخط'),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('الوضع اللوني', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ThemeMode>(
                          segments: const [
                            ButtonSegment(
                              value: ThemeMode.light,
                              label: Text('فاتح'),
                              icon: Icon(Icons.light_mode_outlined, size: 16),
                            ),
                            ButtonSegment(
                              value: ThemeMode.dark,
                              label: Text('ليلي'),
                              icon: Icon(Icons.dark_mode_outlined, size: 16),
                            ),
                            ButtonSegment(
                              value: ThemeMode.system,
                              label: Text('النظام'),
                              icon: Icon(Icons.brightness_auto_outlined, size: 16),
                            ),
                          ],
                          selected: {controller.themeMode},
                          onSelectionChanged: (v) => controller.setThemeMode(v.first),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text('اللون الأساسي للتطبيق', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: AccentPreset.all.map((preset) {
                          final selected = s.accentKey == preset.key;
                          return InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () => controller.updateDisplaySettings(
                              s.copyWith(accentKey: preset.key),
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: selected ? preset.color.withAlpha(28) : Colors.transparent,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: selected ? preset.color : theme.colorScheme.outlineVariant,
                                  width: selected ? 2 : 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircleAvatar(radius: 8, backgroundColor: preset.color),
                                  const SizedBox(width: 6),
                                  Text(
                                    preset.label,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('حجم الخط', style: TextStyle(fontWeight: FontWeight.bold)),
                          Text(
                            '${(s.fontScale * 100).round()}%',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: s.fontScale,
                        min: 0.88,
                        max: 1.24,
                        divisions: 6,
                        label: '${(s.fontScale * 100).round()}%',
                        onChanged: (v) => controller.updateDisplaySettings(s.copyWith(fontScale: v)),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 18),
              // 2. Layout, Items Table/List & Sort
              _SectionTitle(icon: Icons.view_agenda_outlined, title: 'نمط عرض البطاقات وسلة الأصناف'),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('طريقة عرض سلة الأصناف', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<ItemsViewMode>(
                          segments: const [
                            ButtonSegment(
                              value: ItemsViewMode.table,
                              label: Text('جدول منظم'),
                              icon: Icon(Icons.table_chart_outlined, size: 16),
                            ),
                            ButtonSegment(
                              value: ItemsViewMode.list,
                              label: Text('قائمة'),
                              icon: Icon(Icons.view_list_outlined, size: 16),
                            ),
                          ],
                          selected: {s.itemsViewMode},
                          onSelectionChanged: (v) =>
                              controller.updateDisplaySettings(s.copyWith(itemsViewMode: v.first)),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text('كثافة بطاقة الطلب', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<CardDensity>(
                          segments: const [
                            ButtonSegment(value: CardDensity.detailed, label: Text('مفصّل')),
                            ButtonSegment(value: CardDensity.balanced, label: Text('متوازن')),
                            ButtonSegment(value: CardDensity.compact, label: Text('مضغوط')),
                          ],
                          selected: {s.cardDensity},
                          onSelectionChanged: (v) {
                            final d = v.first;
                            if (d == CardDensity.compact) {
                              controller.updateDisplaySettings(
                                s.copyWith(
                                  cardDensity: d,
                                  showInlineItems: false,
                                  showOrderImagesInCard: false,
                                  showOrderNotesInCard: false,
                                ),
                              );
                            } else if (d == CardDensity.detailed) {
                              controller.updateDisplaySettings(
                                s.copyWith(
                                  cardDensity: d,
                                  showInlineItems: true,
                                  showOrderImagesInCard: true,
                                  showOrderNotesInCard: true,
                                  showQuickContactButtons: true,
                                  showQuickStatusButtons: true,
                                ),
                              );
                            } else {
                              controller.updateDisplaySettings(s.copyWith(cardDensity: d));
                            }
                          },
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text('ترتيب الطلبات الافتراضي', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<OrderSortMode>(
                        value: s.sortMode,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.sort_rounded),
                        ),
                        items: const [
                          DropdownMenuItem(value: OrderSortMode.newest, child: Text('الأحدث أولاً')),
                          DropdownMenuItem(value: OrderSortMode.oldest, child: Text('الأقدم أولاً')),
                          DropdownMenuItem(value: OrderSortMode.activeFirst, child: Text('الطلبات النشطة أولاً')),
                          DropdownMenuItem(value: OrderSortMode.highestDue, child: Text('الأعلى مبلغاً مستحقاً')),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            controller.updateDisplaySettings(s.copyWith(sortMode: v));
                          }
                        },
                      ),
                      const SizedBox(height: 16),
                      const Text('عدد المنتجات الظاهرة داخل البطاقة', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<int>(
                          segments: const [
                            ButtonSegment(value: 3, label: Text('3 أصناف')),
                            ButtonSegment(value: 5, label: Text('5 أصناف')),
                            ButtonSegment(value: 999, label: Text('عرض الكل')),
                          ],
                          selected: {s.maxInlineItems == 3 || s.maxInlineItems == 5 ? s.maxInlineItems : 999},
                          onSelectionChanged: (v) =>
                              controller.updateDisplaySettings(s.copyWith(maxInlineItems: v.first)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 18),
              // 3. Contact & Phone options
              _SectionTitle(icon: Icons.contact_phone_outlined, title: 'خيارات التواصل والهاتف'),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text('إظهار رقم الهاتف قابلاً للنسخ'),
                      subtitle: const Text('عرض الرقم مع زر نسخ فوري بضغطة واحدة'),
                      value: s.showCopyablePhone,
                      onChanged: (v) => controller.updateDisplaySettings(s.copyWith(showCopyablePhone: v)),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text('إظهار زر رسائل SMS العادية'),
                      subtitle: const Text('إرسال رسالة نصية مباشرة للعميل بجانب الاتصال وواتساب'),
                      value: s.showSmsButton,
                      onChanged: (v) => controller.updateDisplaySettings(s.copyWith(showSmsButton: v)),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text('أزرار الاتصال وواتساب السريعة'),
                      subtitle: const Text('يدعم تعدد أرقام الهواتف لكل عميل'),
                      value: s.showQuickContactButtons,
                      onChanged: (v) =>
                          controller.updateDisplaySettings(s.copyWith(showQuickContactButtons: v)),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),
              // 4. Dashboard Toggles
              _SectionTitle(icon: Icons.tune_rounded, title: 'عناصر الشاشة الرئيسية والبطاقات'),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text('بطاقة الرصيد الكلي العلوية'),
                      value: s.showBalanceCard,
                      onChanged: (v) => controller.updateDisplaySettings(s.copyWith(showBalanceCard: v)),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text('شبكة الإحصائيات السريعة (4 بطاقات)'),
                      value: s.showDashboardStatsGrid,
                      onChanged: (v) => controller.updateDisplaySettings(s.copyWith(showDashboardStatsGrid: v)),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text('عرض سلة المنتجات داخل البطاقة'),
                      value: s.showInlineItems,
                      onChanged: (v) => controller.updateDisplaySettings(s.copyWith(showInlineItems: v)),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text('مربعات تجهيز الأصناف داخل البطاقة'),
                      value: s.showInlinePrepCheckboxes,
                      onChanged: (v) =>
                          controller.updateDisplaySettings(s.copyWith(showInlinePrepCheckboxes: v)),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text('إظهار الإجمالي/الأسعار في الأصناف'),
                      value: s.showItemPrices,
                      onChanged: (v) => controller.updateDisplaySettings(s.copyWith(showItemPrices: v)),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text('إظهار صور الطلب المصغرة'),
                      value: s.showOrderImagesInCard,
                      onChanged: (v) => controller.updateDisplaySettings(s.copyWith(showOrderImagesInCard: v)),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text('إظهار تنبيهات تعديلات الطلب'),
                      value: s.showModificationsBanner,
                      onChanged: (v) =>
                          controller.updateDisplaySettings(s.copyWith(showModificationsBanner: v)),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text('إظهار الملاحظات وروابط الخرائط'),
                      value: s.showOrderNotesInCard,
                      onChanged: (v) => controller.updateDisplaySettings(s.copyWith(showOrderNotesInCard: v)),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text('أزرار التوصيل السريعة في البطاقة'),
                      subtitle: const Text('تم التوصيل / فشل التوصيل / إضافة ملاحظة'),
                      value: s.showQuickStatusButtons,
                      onChanged: (v) => controller.updateDisplaySettings(s.copyWith(showQuickStatusButtons: v)),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
              title: const Text('إشعارات الطلبات الجديدة والتعديلات'),
              subtitle: const Text('تشغيل إشعار النظام والصوت عند إضافة أو تعديل أي طلب'),
              value: s.enableOrderNotifications,
              onChanged: (v) => controller.updateDisplaySettings(s.copyWith(enableOrderNotifications: v)),
            ),
            const Divider(height: 1),
            SwitchListTile(
              title: const Text('النافذة المنبثقة الفورية للتعديلات'),
              subtitle: const Text('إظهار نافذة ملونة بتفاصيل الصنف أو الرقم أو العنوان المعدّل داخل التطبيق'),
              value: s.enableOrderChangePopup,
              onChanged: (v) => controller.updateDisplaySettings(s.copyWith(enableOrderChangePopup: v)),
            ),
            const Divider(height: 1),
            SwitchListTile(
              title: const Text('إظهار زر مسار اليوم (الخريطة)'),
              subtitle: const Text('عرض أو إخفاء زر ترتيب المسار على الخريطة في أعلى شاشة الطلبات'),
              value: s.showRouteMapButton,
              onChanged: (v) => controller.updateDisplaySettings(s.copyWith(showRouteMapButton: v)),
            ),
            const Divider(height: 1),
            SwitchListTile(
              title: const Text('شارة وقت التوصيل الذكية'),
              subtitle: const Text('تمييز الطلبات تلقائياً بشارة ملونة (صباحي، الظهر، العصر، بعد العشاء، الساعة...)'),
              value: s.showDeliveryTimeBadge,
              onChanged: (v) => controller.updateDisplaySettings(s.copyWith(showDeliveryTimeBadge: v)),
            ),
            const Divider(height: 1),
            SwitchListTile(
              title: const Text('إخفاء الطلبات الموصلة افتراضياً'),
              subtitle: const Text('إبعاد الطلبات الموصلة من القائمة الرئيسية (يمكن عرضها من فلتر تم التسليم)'),
              value: s.hideDeliveredByDefault,
              onChanged: (v) => controller.updateDisplaySettings(s.copyWith(hideDeliveredByDefault: v)),
            ),
            const Divider(height: 1),
            SwitchListTile(
                      title: const Text('إظهار تاريخ ووقت الطلب'),
                      value: s.showOrderDate,
                      onChanged: (v) => controller.updateDisplaySettings(s.copyWith(showOrderDate: v)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final IconData icon;
  final String title;

  const _SectionTitle({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}
