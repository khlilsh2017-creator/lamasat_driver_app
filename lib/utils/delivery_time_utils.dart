import 'package:flutter/material.dart';
import '../models/driver_models.dart';

enum DeliveryTimePeriod {
  morning,
  dhuhr,
  afterDhuhr,
  asr,
  afterAsr,
  maghrib,
  afterMaghrib,
  isha,
  afterIsha,
  evening,
  specificTime,
}

class DeliveryTimeInfo {
  final DeliveryTimePeriod period;
  final String label;
  final IconData icon;
  final Color color;

  const DeliveryTimeInfo({
    required this.period,
    required this.label,
    required this.icon,
    required this.color,
  });
}

class DeliveryTimeUtils {
  static const Map<String, String> _arabicDigits = {
    '٠': '0',
    '١': '1',
    '٢': '2',
    '٣': '3',
    '٤': '4',
    '٥': '5',
    '٦': '6',
    '٧': '7',
    '٨': '8',
    '٩': '9',
  };

  static const Map<String, String> _wordHours = {
    'الواحده': '1',
    'واحده': '1',
    'وحده': '1',
    'الثانيه': '2',
    'ثنتين': '2',
    'اثنتين': '2',
    'ثنتي': '2',
    'الثالثه': '3',
    'ثلاث': '3',
    'ثلاثه': '3',
    'الرابعه': '4',
    'اربع': '4',
    'اربعه': '4',
    'الخامسه': '5',
    'خمس': '5',
    'خمسه': '5',
    'السادسه': '6',
    'ست': '6',
    'سته': '6',
    'السابعه': '7',
    'سبع': '7',
    'سبعه': '7',
    'الثامنه': '8',
    'ثمان': '8',
    'ثمانيه': '8',
    'التاسعه': '9',
    'تسع': '9',
    'تسعه': '9',
    'العاشره': '10',
    'عشر': '10',
    'عشره': '10',
    'احدعش': '11',
    'احدى عشر': '11',
    'الحاديه عشر': '11',
    'اثنعش': '12',
    'اثنا عشر': '12',
    'الثانيه عشر': '12',
  };

  static String _normalize(String raw) {
    var s = raw;
    _arabicDigits.forEach((ar, en) {
      s = s.replaceAll(ar, en);
    });
    // Strip URLs so numbers inside links never trigger time detection
    s = s.replaceAll(RegExp(r'https?://\S+'), ' ');
    // Strip tashkeel / tatweel
    s = s.replaceAll(RegExp(r'[\u064B-\u065F\u0670\u0640]'), '');
    s = s
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll('ئ', 'ي')
        .replaceAll('ؤ', 'و');
    s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return s;
  }

  static bool _hasWord(String text, String pattern) {
    return RegExp('(?<![\\u0621-\\u064A])(?:$pattern)(?![\\u0621-\\u064A])').hasMatch(text);
  }

  static String? _extractSpecificClock(String norm) {
    // 1) Range: "من الساعة 4 الى 6" or "من 4 الى 6" (only when 1..12)
    final rangeMatch = RegExp(
      r'(?:من\s+(?:ال?ساعه\s+)?)(1[0-2]|[1-9])(?::([0-5]\d))?\s*(?:الي|ل|لحد|حتى|-)\s*(?:ال?ساعه\s+)?(1[0-2]|[1-9])(?::([0-5]\d))?(?!\d)',
    ).firstMatch(norm);
    if (rangeMatch != null) {
      final h1 = rangeMatch.group(1)!;
      final m1 = rangeMatch.group(2);
      final h2 = rangeMatch.group(3)!;
      final m2 = rangeMatch.group(4);
      final t1 = m1 != null ? '$h1:$m1' : h1;
      final t2 = m2 != null ? '$h2:$m2' : h2;
      return 'من $t1 إلى $t2';
    }

    // 2) Explicit "الساعة / ساعة" + optional "قبل/بعد/حول" + numeric hour (1..12) + optional minutes or "ونص/وربع"
    final explicitClock = RegExp(
      r'(?:(قبل|بعد|حول|عند|على|علي)\s+)?(?:ال?ساعه)\s*(1[0-2]|[1-9])(?::([0-5]\d))?(?:\s*(ونصف|ونص|وربع|الا ربع))?(?!\d)',
    ).firstMatch(norm);
    if (explicitClock != null) {
      final prep = explicitClock.group(1);
      final h = explicitClock.group(2)!;
      final m = explicitClock.group(3);
      final frac = explicitClock.group(4);
      final prefix = (prep == 'قبل' || prep == 'بعد') ? '$prep ' : '';
      var timeStr = m != null ? '$h:$m' : h;
      if (frac != null) {
        if (frac == 'ونص' || frac == 'ونصف') {
          timeStr = '$h:30';
        } else if (frac == 'وربع') {
          timeStr = '$h:15';
        } else if (frac == 'الا ربع') {
          timeStr = '$h إلا ربع';
        }
      }
      return '${prefix}الساعة $timeStr';
    }

    // 3) Explicit "الساعة / ساعة" + written Arabic hour word
    final wordClock = RegExp(
      r'(?:(قبل|بعد)\s+)?(?:ال?ساعه)\s+(الواحده|واحده|وحده|الثانيه|ثنتين|اثنتين|ثنتي|الثالثه|ثلاثه|ثلاث|الرابعه|اربعه|اربع|الخامسه|خمسه|خمس|السادسه|سته|ست|السابعه|سبعه|سبع|الثامنه|ثمانيه|ثمان|التاسعه|تسعه|تسع|العاشره|عشره|عشر|احدعش|احدى عشر|الحاديه عشر|اثنعش|اثنا عشر|الثانيه عشر)(?:\s*(ونصف|ونص|وربع))?',
    ).firstMatch(norm);
    if (wordClock != null) {
      final prep = wordClock.group(1);
      final w = wordClock.group(2)!;
      final frac = wordClock.group(3);
      final h = _wordHours[w];
      if (h != null) {
        final prefix = (prep == 'قبل' || prep == 'بعد') ? '$prep ' : '';
        final suffix = (frac == 'ونص' || frac == 'ونصف')
            ? ':30'
            : (frac == 'وربع' ? ':15' : '');
        return '${prefix}الساعة $h$suffix';
      }
    }

    // 4) Numeric hour directly before period word: "4 العصر", "10 صباحا", "9 مساء", "8 م", "10 ص"
    // Guard against street numbers ("شارع 14", "شارع 60")
    final beforePeriod = RegExp(
      r'(?<!شارع\s)(?<!رقم\s)(?<!\d)(?:(قبل|بعد)\s+)?(1[0-2]|[1-9])(?::([0-5]\d))?\s*(?:صباحا|صباح|الصباح|الصبح|ظهرا|الظهر|الضهر|عصرا|العصر|مغربا|المغرب|العشاء|العشا|مساء|المساء|ص(?![\u0621-\u064A])|م(?![\u0621-\u064A]))',
    ).firstMatch(norm);
    if (beforePeriod != null) {
      final prep = beforePeriod.group(1);
      final h = beforePeriod.group(2)!;
      final m = beforePeriod.group(3);
      final prefix = (prep == 'قبل' || prep == 'بعد') ? '$prep ' : '';
      final timeStr = m != null ? '$h:$m' : h;
      return '${prefix}الساعة $timeStr';
    }

    return null;
  }

  static DeliveryTimeInfo? detectFromText(String rawText) {
    if (rawText.trim().isEmpty) return null;
    final norm = _normalize(rawText);
    if (norm.isEmpty) return null;

    final clock = _extractSpecificClock(norm);

    DeliveryTimePeriod? period;
    String? periodStandalone;
    String? periodWithClock;
    IconData icon = Icons.schedule_rounded;
    Color color = const Color(0xFF0284C7);

    if (_hasWord(norm, r'بعد\s+ال?عشاء|بعد\s+ال?عشا|بعد\s+صلاه\s+ال?عشاء|بعد\s+صلاه\s+ال?عشا')) {
      period = DeliveryTimePeriod.afterIsha;
      periodStandalone = 'بعد العشاء';
      periodWithClock = 'بعد العشاء';
      icon = Icons.bedtime_rounded;
      color = const Color(0xFF4338CA);
    } else if (_hasWord(norm, r'ال?عشاء|وقت\s+ال?عشاء|وقت\s+ال?عشا|ال?عشا')) {
      period = DeliveryTimePeriod.isha;
      periodStandalone = 'وقت العشاء';
      periodWithClock = 'العشاء';
      icon = Icons.nights_stay_rounded;
      color = const Color(0xFF4F46E5);
    } else if (_hasWord(norm, r'بعد\s+ال?مغرب|بعد\s+صلاه\s+ال?مغرب|بعدالمغرب')) {
      period = DeliveryTimePeriod.afterMaghrib;
      periodStandalone = 'بعد المغرب';
      periodWithClock = 'بعد المغرب';
      icon = Icons.nights_stay_outlined;
      color = const Color(0xFF7C3AED);
    } else if (_hasWord(norm, r'ال?مغرب|مغربا|وقت\s+ال?مغرب')) {
      period = DeliveryTimePeriod.maghrib;
      periodStandalone = 'وقت المغرب';
      periodWithClock = 'المغرب';
      icon = Icons.wb_twilight_rounded;
      color = const Color(0xFF9333EA);
    } else if (_hasWord(norm, r'بعد\s+ال?عصر|بعد\s+صلاه\s+ال?عصر|بعدالعصر')) {
      period = DeliveryTimePeriod.afterAsr;
      periodStandalone = 'بعد العصر';
      periodWithClock = 'بعد العصر';
      icon = Icons.wb_twilight_rounded;
      color = const Color(0xFFC2410C);
    } else if (_hasWord(norm, r'ال?عصر|عصرا|وقت\s+ال?عصر|ال?عصريه')) {
      period = DeliveryTimePeriod.asr;
      periodStandalone = 'العصر';
      periodWithClock = 'العصر';
      icon = Icons.wb_sunny_outlined;
      color = const Color(0xFFEA580C);
    } else if (_hasWord(norm, r'بعد\s+ال?ظهر|بعد\s+ال?ضهر|بعدالظهر|بعد\s+صلاه\s+ال?ظهر')) {
      period = DeliveryTimePeriod.afterDhuhr;
      periodStandalone = 'بعد الظهر';
      periodWithClock = 'بعد الظهر';
      icon = Icons.wb_sunny_rounded;
      color = const Color(0xFFD97706);
    } else if (_hasWord(norm, r'ال?ظهر|ال?ضهر|ظهرا|وقت\s+ال?ظهر|مع\s+ال?ظهر|ال?ظهريه')) {
      period = DeliveryTimePeriod.dhuhr;
      periodStandalone = 'وقت الظهر';
      periodWithClock = 'الظهر';
      icon = Icons.light_mode_rounded;
      color = const Color(0xFFCA8A04);
    } else if (_hasWord(norm, r'ال?صباح|صباحا|صباحي|صباح|ال?صبح|صبح|بدري|قبل\s+ال?ظهر|قبل\s+ال?ضهر') ||
        RegExp(r'(?<!\d)(?:1[0-2]|[1-9])(?::[0-5]\d)?\s*ص(?![\u0621-\u064A])').hasMatch(norm)) {
      period = DeliveryTimePeriod.morning;
      periodStandalone = 'توصيل صباحي';
      periodWithClock = 'صباحاً';
      icon = Icons.wb_sunny_rounded;
      color = const Color(0xFF0284C7);
    } else if (_hasWord(norm, r'ال?مساء|مساء|مسائي|بالليل|في\s+الليل|الليل|ليلا|ليل') ||
        RegExp(r'(?<!\d)(?:1[0-2]|[1-9])(?::[0-5]\d)?\s*م(?![\u0621-\u064A])').hasMatch(norm)) {
      period = DeliveryTimePeriod.evening;
      periodStandalone = 'توصيل مسائي';
      periodWithClock = 'مساءً';
      icon = Icons.dark_mode_rounded;
      color = const Color(0xFF3730A3);
    }

    if (period != null && clock != null) {
      return DeliveryTimeInfo(
        period: period,
        label: '$clock $periodWithClock',
        icon: icon,
        color: color,
      );
    }
    if (period != null) {
      return DeliveryTimeInfo(
        period: period,
        label: periodStandalone!,
        icon: icon,
        color: color,
      );
    }
    if (clock != null) {
      return DeliveryTimeInfo(
        period: DeliveryTimePeriod.specificTime,
        label: clock,
        icon: Icons.schedule_rounded,
        color: const Color(0xFF0D9488),
      );
    }
    return null;
  }

  static DeliveryTimeInfo? detectForOrder(DriverOrder order) {
    final parts = <String>[
      order.customerAddress,
      order.orderNote ?? '',
      order.deliveryNotes ?? '',
      for (final item in order.items) item.note ?? '',
    ];
    final combined = parts.where((p) => p.trim().isNotEmpty).join(' • ');
    return detectFromText(combined);
  }
}
