import 'package:flutter/material.dart';
import '../models/connection_models.dart';
import '../services/driver_controller.dart';
import 'connection_settings_sheet.dart';
import 'display_settings_screen.dart';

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

        // Display Customization prominent card
        Card(
          child: ListTile(
            leading: Icon(Icons.tune_rounded, color: theme.colorScheme.primary),
            title: const Text(
              'تخصيص العرض والواجهة',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: const Text(
              'كثافة البطاقات، إظهار المنتجات، حجم الخط، الألوان، والترتيب',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => DisplaySettingsScreen.open(context, controller),
          ),
        ),
        const SizedBox(height: 14),

        // Connection & Offline Queue card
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
                                    : (res.permanentFailedCount > 0
                                        ? 'يوجد ${res.permanentFailedCount} عملية مرفوضة تحتاج مراجعة الإدارة'
                                        : (res.remainingCount == 0
                                            ? 'لا توجد عمليات معلقة للمزامنة'
                                            : 'تعذرت المزامنة حالياً — تأكد من الاتصال')),
                              ),
                            ),
                          );
                        },
                  child: Text(controller.queue.isSyncing ? 'جاري...' : 'مزامنة'),
                ),
              ),
              if (controller.queue.permanentFailures.isNotEmpty) ...[
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '⚠️ عمليات مرفوضة من السيرفر (تحتاج مراجعة الإدارة):',
                        style: TextStyle(
                          color: Color(0xFFDC2626),
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...controller.queue.permanentFailures.map((op) {
                        final targetId = op.payload['order_id'] ?? op.payload['return_id'] ?? '';
                        final opLabel = op.type == 'confirm_return'
                            ? 'تأكيد مرتجع #$targetId'
                            : op.type == 'add_note'
                                ? 'ملاحظة للطلب #$targetId'
                                : 'تحديث توصيل #$targetId';
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDC2626).withAlpha(18),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFDC2626).withAlpha(90)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(opLabel, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              if (op.lastError != null && op.lastError!.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  op.lastError!,
                                  style: const TextStyle(fontSize: 11.5, color: Color(0xFFDC2626)),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  FilledButton.tonalIcon(
                                    style: FilledButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
                                    ),
                                    onPressed: () => controller.retryPermanentFailedOperation(op.operationId),
                                    icon: const Icon(Icons.refresh_rounded, size: 16),
                                    label: const Text('إعادة المحاولة', style: TextStyle(fontSize: 12)),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFFDC2626),
                                      side: const BorderSide(color: Color(0xFFDC2626)),
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
                                    ),
                                    onPressed: () => controller.discardFailedOperation(op.operationId),
                                    icon: const Icon(Icons.delete_outline_rounded, size: 16),
                                    label: const Text('حذف', style: TextStyle(fontSize: 12)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              ],
            ],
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
            'مندوبي - لمسات منزلية • الإصدار 2.8.2',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}
