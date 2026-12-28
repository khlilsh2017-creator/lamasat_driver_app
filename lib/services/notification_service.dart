import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../models/driver_models.dart';
import '../utils/financial_utils.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static const AndroidNotificationChannel _ordersChannel = AndroidNotificationChannel(
    'lamasat_driver_orders',
    'طلبات التوصيل الجديدة',
    description: 'تنبيهات عند إسناد طلبات جديدة للمندوب',
    importance: Importance.high,
    playSound: true,
    enableVibration: true,
  );

  static Future<void> init() async {
    if (_initialized) return;
    try {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const settings = InitializationSettings(android: androidInit);
      await _plugin.initialize(settings);

      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.createNotificationChannel(_ordersChannel);
      await androidPlugin?.requestNotificationsPermission();
      _initialized = true;
    } catch (_) {
      // Safe fallback if notification channel fails on older devices
    }
  }

  static Future<void> notifyNewOrders({
    required int count,
    String? firstCustomer,
    int? firstOrderId,
  }) async {
    try {
      await HapticFeedback.heavyImpact();
      await SystemSound.play(SystemSoundType.alert);
    } catch (_) {}

    if (!_initialized) return;
    try {
      final title = count == 1
          ? 'طلب توصيل جديد #$firstOrderId'
          : 'لديك $count طلبات توصيل جديدة';
      final body = count == 1 && firstCustomer != null
          ? 'العميل: $firstCustomer — افتح التطبيق لمراجعة التفاصيل'
          : 'تم إسناد طلبات جديدة لحسابك، اضغط للمراجعة';

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'lamasat_driver_orders',
          'طلبات التوصيل الجديدة',
          channelDescription: 'تنبيهات عند إسناد طلبات جديدة للمندوب',
          importance: Importance.high,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
        ),
      );
      await _plugin.show(
        DateTime.now().millisecondsSinceEpoch % 100000,
        title,
        body,
        details,
      );
    } catch (_) {}
  }

  static Future<void> notifyOrderModified({
    required int orderId,
    required String customerName,
    required List<String> summaryLines,
  }) async {
    try {
      await HapticFeedback.heavyImpact();
      await SystemSound.play(SystemSoundType.alert);
    } catch (_) {}

    if (!_initialized) return;
    try {
      final title = 'تعديل على الطلب #$orderId ($customerName)';
      final body = summaryLines.isEmpty
          ? 'تم تعديل تفاصيل الطلب — افتح التطبيق للمراجعة'
          : summaryLines.take(4).join('\n');

      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          'lamasat_driver_orders',
          'طلبات التوصيل الجديدة',
          channelDescription: 'تنبيهات الطلبات الجديدة وتعديلات الطلبات',
          importance: Importance.high,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          styleInformation: BigTextStyleInformation(body),
        ),
      );
      await _plugin.show(
        (orderId * 31 + DateTime.now().second) % 100000,
        title,
        body,
        details,
      );
    } catch (_) {}
  }

  static Future<void> showRemoteNotification({
    required String title,
    required String body,
  }) async {
    try {
      await HapticFeedback.heavyImpact();
      await SystemSound.play(SystemSoundType.alert);
    } catch (_) {}

    if (!_initialized) return;
    try {
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          'lamasat_driver_orders',
          'طلبات التوصيل الجديدة',
          channelDescription: 'تنبيهات الطلبات الجديدة وتعديلات الطلبات',
          importance: Importance.high,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          styleInformation: BigTextStyleInformation(body),
        ),
      );
      await _plugin.show(
        DateTime.now().millisecondsSinceEpoch % 100000,
        title,
        body,
        details,
      );
    } catch (_) {}
  }

  static Future<void> notifyStorePendingAlerts(List<StorePendingAlert> alerts) async {
    if (alerts.isEmpty) return;
    try {
      await HapticFeedback.heavyImpact();
      await SystemSound.play(SystemSoundType.alert);
    } catch (_) {}

    if (!_initialized) return;
    try {
      for (final alert in alerts) {
        final regionPart = alert.region.trim().isNotEmpty ? ' (${alert.region.trim()})' : '';
        final amountStr = FinancialUtils.formatAmount(alert.totalAmount, suffix: 'ريال');
        final title = '🛍️ طلب من المتجر #${alert.storeOrderId} — بحاجة لمراجعة الموظف';
        final body =
            'العميل: ${alert.customerName}$regionPart • $amountStr — يرجى التواصل مع الموظف لمراجعة واعتماد الطلب.';

        final details = NotificationDetails(
          android: AndroidNotificationDetails(
            'lamasat_driver_orders',
            'طلبات التوصيل الجديدة',
            channelDescription: 'تنبيهات الطلبات الجديدة وطلبات المتجر المعلّقة',
            importance: Importance.high,
            priority: Priority.high,
            playSound: true,
            enableVibration: true,
            styleInformation: BigTextStyleInformation(body),
          ),
        );
        await _plugin.show(
          (70000 + alert.storeOrderId) % 100000,
          title,
          body,
          details,
        );
      }
    } catch (_) {}
  }
}
