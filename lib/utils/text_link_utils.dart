import 'dart:math';
import 'package:url_launcher/url_launcher.dart';

class TextLinkUtils {
  static final RegExp _urlRegex = RegExp(
    r'((?:https?:\/\/|www\.)[^\s<>"]+)',
    caseSensitive: false,
  );

  static List<String> extractAllUrls(String? text) {
    if (text == null || text.trim().isEmpty) return [];
    final matches = _urlRegex.allMatches(text);
    final seen = <String>{};
    final urls = <String>[];
    for (final m in matches) {
      var u = (m.group(0) ?? '').trim();
      u = u.replaceAll(RegExp(r'[.,;:!?\)\]]+$'), '');
      if (u.isEmpty) continue;
      if (!u.toLowerCase().startsWith('http://') && !u.toLowerCase().startsWith('https://')) {
        u = 'https://$u';
      }
      if (seen.add(u)) {
        urls.add(u);
      }
    }
    return urls;
  }

  static bool isMapUrl(String url) {
    final lower = url.toLowerCase();
    return lower.contains('maps.google') ||
        lower.contains('google.com/maps') ||
        lower.contains('goo.gl/maps') ||
        lower.contains('maps.app.goo.gl') ||
        lower.contains('waze.com') ||
        lower.contains('openstreetmap.org') ||
        lower.contains('apple.com/maps');
  }

  static String? detectMapLink(String? text) {
    for (final u in extractAllUrls(text)) {
      if (isMapUrl(u)) return u;
    }
    return null;
  }

  static String stripUrls(String? text) {
    if (text == null || text.trim().isEmpty) return '';
    var cleaned = text;
    for (final u in extractAllUrls(text)) {
      cleaned = cleaned.replaceAll(u, '');
      final noProto = u.replaceFirst(RegExp(r'^https?:\/\/', caseSensitive: false), '');
      cleaned = cleaned.replaceAll(noProto, '');
    }
    return cleaned.replaceAll(RegExp(r'\s{2,}'), ' ').trim();
  }

  /// Split multiple phone numbers separated by comma, dash, slash, or pipe (cloud parity)
  static List<String> splitPhones(String? raw) {
    if (raw == null || raw.trim().isEmpty) return [];
    return raw
        .split(RegExp(r'[,/\-|]+'))
        .map((e) => e.trim())
        .where((e) => e.replaceAll(RegExp(r'\D'), '').length >= 6)
        .toList();
  }

  static String normalizeYemenPhone(String raw) {
    var digits = raw.replaceAll(RegExp(r'[^\d+]'), '');
    if (digits.startsWith('00')) {
      digits = digits.substring(2);
    }
    if (digits.startsWith('+')) {
      digits = digits.substring(1);
    }
    if (digits.startsWith('967')) {
      return digits;
    }
    if (digits.startsWith('0') && digits.length >= 9) {
      return '967${digits.substring(1)}';
    }
    if (digits.length == 9 && (digits.startsWith('7') || digits.startsWith('1'))) {
      return '967$digits';
    }
    return digits;
  }

  static Future<bool> callPhone(String phone) async {
    final cleaned = phone.replaceAll(RegExp(r'[^\d+]'), '');
    if (cleaned.isEmpty) return false;
    final uri = Uri(scheme: 'tel', path: cleaned);
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<bool> openWhatsApp(String phone, {String? message}) async {
    final normalized = normalizeYemenPhone(phone);
    if (normalized.isEmpty) return false;
    final query = (message != null && message.trim().isNotEmpty)
        ? '?text=${Uri.encodeComponent(message.trim())}'
        : '';
    final uri = Uri.parse('https://wa.me/$normalized$query');
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static Future<bool> openExternalUrl(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null) return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  static DateTime? parseOrderDateTime(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final dt = DateTime.tryParse(raw.trim());
    if (dt == null) return null;
    return dt.isUtc ? dt.add(const Duration(hours: 3)) : dt;
  }

  static String formatOrderDate(String? raw) {
    final local = parseOrderDateTime(raw);
    if (local == null) return raw ?? 'تاريخ غير محدد';
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final hour24 = local.hour;
    final isPm = hour24 >= 12;
    final hour12 = hour24 == 0 ? 12 : (hour24 > 12 ? hour24 - 12 : hour24);
    final hh = hour12.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    final suffix = isPm ? 'م' : 'ص';
    return '$y/$m/$d • $hh:$mm $suffix';
  }

  static String periodArabicLabel(String period) {
    switch (period) {
      case 'today':
      case 'day':
        return 'اليوم';
      case 'last2days':
        return 'آخر يومين';
      case 'week':
        return 'آخر 7 أيام';
      case 'month':
        return 'آخر 30 يوم';
      default:
        return 'الكل';
    }
  }

  static const List<String> driverTips = [
    'تأكد من مراجعة قائمة تجهيز الأصناف قبل الانطلاق لتوفير الوقت عند العميل.',
    'في الطلبات المختلطة أو المدفوعة مسبقاً، راجع المبلغ المستحق في البطاقة قبل التحصيل.',
    'التواصل مع العميل عبر واتساب أو اتصال قبل الوصول بدقائق يقلل فرص فشل التسليم.',
    'استخدم وضع البطاقات السريعة (Swipe) لتحديث حالة الطلبات بيد واحدة بسهولة أثناء التوصيل.',
    'عند انقطاع الإنترنت، لا تقلق — يتم حفظ التحديثات محلياً ومزامنتها تلقائياً فور عودة الشبكة.',
    'يمكنك تخصيص طريقة عرض البطاقات وحجم الخط والألوان من قائمة تخصيص العرض في أي وقت.',
  ];

  static String randomDriverTip() {
    return driverTips[Random().nextInt(driverTips.length)];
  }
}
