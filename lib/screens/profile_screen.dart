import 'package:flutter/material.dart';
import '../models/connection_models.dart';
import '../services/driver_controller.dart';
import 'connection_settings_sheet.dart';

class ProfileScreen extends StatelessWidget {
  final DriverController controller;

  const ProfileScreen({super.key, required this.controller});

  Future<void> _handleLogout(BuildContext context) async {
    final pendingCount = controller.queue.pendingCount;
    if (pendingCount > 0) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: Color(0xFFD97706)),
              SizedBox(width: 8),
              Text('عمليات غير متزامنة'),
            ],
          ),
          content: Text(
            'لديك $pendingCount عملية توصيل أو مرتجع محفوظة محلياً ولم تُرسل للسيرفر بعد.\n\n'
            'يرجى المزامنة أولاً قبل تسجيل الخروج حتى لا تفقد هذه العمليات.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('إلغاء'),
            ),
            FilledButton.icon(
              onPressed: () async {
                Navigator.of(ctx).pop();
                final res = await controller.triggerManualSync();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      res.remainingCount == 0
                          ? 'تمت مزامنة جميع العمليات (${res.syncedCount}) بنجاح!'
                          : 'تمت مزامنة ${res.syncedCount} وبقيت ${res.remainingCount} عملية',
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.sync_rounded),
              label: const Text('مزامنة الآن'),
            ),
          ],
        ),
      );
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تسجيل الخروج'),
        content: const Text('هل أنت متأكد من تسجيل الخروج من حساب المندوب؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('خروج'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await controller.logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = controller.session;
    final snap = controller.apiClient.snapshot;
    final pendingOps = controller.queue.pendingOperations;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: Icon(Icons.person_rounded, size: 30, color: theme.colorScheme.primary),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.displayName ?? 'مندوب التوصيل',
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '@${user?.username ?? ''} • ${user?.role == 'admin' ? 'مدير' : 'مندوب توصيل'}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Connection card
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.router_rounded),
                title: const Text('إعدادات الاتصال والسيرفر'),
                subtitle: Text('${snap.activeRoute.arabicLabel} • ${snap.mode.arabicLabel}\n${snap.activeBaseUrl}'),
                isThreeLine: true,
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => ConnectionSettingsSheet.show(context, controller.apiClient),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.sync_rounded),
                title: const Text('طابور المزامنة المحلي (Offline Queue)'),
                subtitle: Text(
                  pendingOps.isEmpty
                      ? 'جميع العمليات متزامنة مع السيرفر'
                      : 'يوجد ${pendingOps.length} عملية بانتظار الإرسال بالترتيب (FIFO)',
                ),
                trailing: FilledButton.tonal(
                  onPressed: controller.queue.isSyncing
                      ? null
                      : () async {
                          final res = await controller.triggerManualSync();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                res.syncedCount > 0
                                    ? 'تمت مزامنة ${res.syncedCount} عملية (المتبقي: ${res.remainingCount})'
                                    : (res.remainingCount == 0
                                        ? 'لا توجد عمليات معلقة للمزامنة'
                                        : 'تعذرت المزامنة حالياً — تأكد من الاتصال'),
                              ),
                            ),
                          );
                        },
                  child: Text(controller.queue.isSyncing ? 'جاري...' : 'مزامنة'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Theme & App preferences
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'مظهر التطبيق',
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text('فاتح'),
                        icon: Icon(Icons.light_mode_outlined, size: 18),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: Text('ليلي'),
                        icon: Icon(Icons.dark_mode_outlined, size: 18),
                      ),
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text('النظام'),
                        icon: Icon(Icons.brightness_auto_outlined, size: 18),
                      ),
                    ],
                    selected: {controller.themeMode},
                    onSelectionChanged: (s) => controller.setThemeMode(s.first),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.cleaning_services_outlined),
                title: const Text('مسح علامات تجهيز الأصناف'),
                subtitle: const Text('إعادة تعيين قائمة التجهيز المحلية لجميع الطلبات'),
                onTap: () async {
                  await controller.clearAllPreparedItems();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تم مسح قائمة تجهيز الأصناف')),
                  );
                },
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.logout_rounded, color: Color(0xFFDC2626)),
                title: const Text(
                  'تسجيل الخروج',
                  style: TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  pendingOps.isEmpty
                      ? 'إنهاء الجلسة الحالية بأمان'
                      : 'محمي: توجد ${pendingOps.length} عملية غير متزامنة',
                ),
                onTap: () => _handleLogout(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: Text(
            'مندوبي - لمسات منزلية • الإصدار 1.0.0',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}
