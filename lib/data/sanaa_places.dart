class SanaaPlace {
  final String label;
  final int priority; // 3 = roundabout/landmark/hospital/uni, 2 = street, 1 = district
  final double lat;
  final double lng;
  final List<String> keywords;

  const SanaaPlace({
    required this.label,
    required this.priority,
    required this.lat,
    required this.lng,
    required this.keywords,
  });
}

/// Normalizes Arabic text for resilient matching against colloquial spellings.
String normalizeArabicAddress(String input) {
  var s = input.trim();
  if (s.isEmpty) return '';
  // Remove URLs before text matching
  s = s.replaceAll(RegExp(r'https?://\S+', caseSensitive: false), ' ');
  // Remove Arabic diacritics
  s = s.replaceAll(RegExp(r'[\u064B-\u065F\u0670]'), '');
  // Unify hamza, taa marbuta, alif maqsura, ya/waw hamza
  s = s
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll('ئ', 'ي')
      .replaceAll('ؤ', 'و');
  // Keep Arabic letters, digits, Latin letters, and spaces
  s = s.replaceAll(RegExp(r'[^\u0621-\u064A0-9a-zA-Z\s]'), ' ');
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
  return s;
}

/// Matches a written Arabic address against the built-in Sanaa dictionary.
/// Picks highest priority first, then longest keyword match.
SanaaPlace? matchSanaaPlace(String rawAddress) {
  final norm = normalizeArabicAddress(rawAddress);
  if (norm.isEmpty) return null;
  final padded = ' $norm ';

  SanaaPlace? best;
  var bestPriority = -1;
  var bestLength = -1;

  for (final place in sanaaPlaces) {
    for (final kw in place.keywords) {
      final nkw = normalizeArabicAddress(kw);
      if (nkw.isEmpty) continue;
      final matched = padded.contains(' $nkw ') ||
          padded.contains(' ب$nkw ') ||
          padded.contains(' ل$nkw ') ||
          padded.contains(' و$nkw ') ||
          padded.contains(' ال$nkw ');
      if (matched) {
        if (place.priority > bestPriority ||
            (place.priority == bestPriority && nkw.length > bestLength)) {
          bestPriority = place.priority;
          bestLength = nkw.length;
          best = place;
        }
      }
    }
  }
  return best;
}

/// Built-in Sanaa neighborhoods, streets, roundabouts & landmarks dictionary
/// tuned from real customer delivery addresses (100% offline, <2ms lookup).
const List<SanaaPlace> sanaaPlaces = [
  // ================= Priority 3: Roundabouts, Landmarks, Hospitals, Universities =================
  SanaaPlace(label: 'جولة المصباحي', priority: 3, lat: 15.3089, lng: 44.1972, keywords: ['جوله المصباحي', 'المصباحي']),
  SanaaPlace(label: 'جولة الرويشان', priority: 3, lat: 15.3318, lng: 44.1945, keywords: ['جوله الرويشان', 'الرويشان']),
  SanaaPlace(label: 'جولة سبأ', priority: 3, lat: 15.3672, lng: 44.2036, keywords: ['جوله سبا', 'ميدان سبا', 'سبا']),
  SanaaPlace(label: 'جولة عصر', priority: 3, lat: 15.3490, lng: 44.1652, keywords: ['جوله عصر', 'مفرق عصر']),
  SanaaPlace(label: 'جولة آية', priority: 3, lat: 15.3945, lng: 44.2420, keywords: ['جوله ايه', 'ايه']),
  SanaaPlace(label: 'جولة عمران', priority: 3, lat: 15.4050, lng: 44.1965, keywords: ['جوله عمران', 'خط عمران', 'شارع عمران']),
  SanaaPlace(label: 'جولة النصر', priority: 3, lat: 15.3772, lng: 44.2295, keywords: ['جوله النصر', 'النصر']),
  SanaaPlace(label: 'جولة المنعى', priority: 3, lat: 15.3335, lng: 44.2215, keywords: ['جوله المنعي', 'المنعي']),
  SanaaPlace(label: 'جولة شميلة', priority: 3, lat: 15.3050, lng: 44.2195, keywords: ['جوله شميله', 'سوق شميله']),
  SanaaPlace(label: 'جولة ريماس', priority: 3, lat: 15.3245, lng: 44.2055, keywords: ['جوله ريماس', 'ريماس']),
  SanaaPlace(label: 'جولة تعز', priority: 3, lat: 15.3182, lng: 44.2185, keywords: ['جوله تعز']),
  SanaaPlace(label: 'جولة الحصبة', priority: 3, lat: 15.3832, lng: 44.2045, keywords: ['جوله الحصبه', 'فرزه الحصبه']),
  SanaaPlace(label: 'جولة الجمنة', priority: 3, lat: 15.3895, lng: 44.2015, keywords: ['جوله الجمنه', 'الجمنه']),
  SanaaPlace(label: 'جولة مذبح', priority: 3, lat: 15.3635, lng: 44.1720, keywords: ['جوله مذبح', 'سوق مذبح']),
  SanaaPlace(label: 'جولة كنتاكي', priority: 3, lat: 15.3478, lng: 44.1945, keywords: ['جوله كنتاكي', 'كنتاكي']),
  SanaaPlace(label: 'جولة القادسية', priority: 3, lat: 15.3238, lng: 44.1872, keywords: ['جوله القادسيه', 'القادسيه']),
  SanaaPlace(label: 'جولة شملان', priority: 3, lat: 15.3885, lng: 44.1565, keywords: ['جوله شملان', 'سوق شملان']),
  SanaaPlace(label: 'جولة دار سلم', priority: 3, lat: 15.2665, lng: 44.2210, keywords: ['جوله دار سلم', 'فرزه دار سلم']),
  SanaaPlace(label: 'جولة 45', priority: 3, lat: 15.2768, lng: 44.2225, keywords: ['جوله 45', 'جوله خمسه واربعين', 'جوله خمس واربعين']),
  SanaaPlace(label: 'جولة السنباني', priority: 3, lat: 15.3015, lng: 44.2015, keywords: ['جوله السنباني', 'السنباني']),
  SanaaPlace(label: 'جولة الرقاص', priority: 3, lat: 15.3492, lng: 44.1875, keywords: ['جوله الرقاص']),
  SanaaPlace(label: 'جولة حدة', priority: 3, lat: 15.3175, lng: 44.1910, keywords: ['جوله حده']),
  SanaaPlace(label: 'جولة الجامعة / جامعة صنعاء', priority: 3, lat: 15.3620, lng: 44.1892, keywords: ['جوله الجامعه', 'الجامعه الجديده', 'جامعه صنعاء', 'الجامعه القديمه']),
  SanaaPlace(label: 'جامعة الإيمان', priority: 3, lat: 15.3845, lng: 44.1928, keywords: ['جامعه الايمان', 'الايمان']),
  SanaaPlace(label: 'جامعة العلوم والتكنولوجيا', priority: 3, lat: 15.3718, lng: 44.1705, keywords: ['جامعه العلوم', 'العلوم والتكنولوجيا']),
  SanaaPlace(label: 'الجامعة اللبنانية', priority: 3, lat: 15.3125, lng: 44.1965, keywords: ['الجامعه اللبنانيه', 'اللبنانيه']),
  SanaaPlace(label: 'كلية الشرطة', priority: 3, lat: 15.3415, lng: 44.2012, keywords: ['كليه الشرطه']),
  SanaaPlace(label: 'مستشفى الكويت', priority: 3, lat: 15.3568, lng: 44.1912, keywords: ['مستشفي الكويت', 'الكويت']),
  SanaaPlace(label: 'مستشفى الثورة', priority: 3, lat: 15.3585, lng: 44.2125, keywords: ['مستشفي الثوره', 'الثوره']),
  SanaaPlace(label: 'مستشفى الجمهوري', priority: 3, lat: 15.3472, lng: 44.2028, keywords: ['مستشفي الجمهوري', 'الجمهوري']),
  SanaaPlace(label: 'مستشفى السبعين', priority: 3, lat: 15.3275, lng: 44.2050, keywords: ['مستشفي السبعين']),
  SanaaPlace(label: 'مستشفى العلوم والتكنولوجيا', priority: 3, lat: 15.3695, lng: 44.1688, keywords: ['مستشفي العلوم']),
  SanaaPlace(label: 'مستشفى المتوكل', priority: 3, lat: 15.3355, lng: 44.1995, keywords: ['مستشفي المتوكل', 'المتوكل']),
  SanaaPlace(label: 'مستشفى 48', priority: 3, lat: 15.2635, lng: 44.2285, keywords: ['مستشفي 48', 'مستشفي ثمانيه واربعين']),
  SanaaPlace(label: 'المستشفى السعودي الألماني', priority: 3, lat: 15.3975, lng: 44.1945, keywords: ['السعودي الالماني', 'الالماني']),
  SanaaPlace(label: 'مستشفى آزال', priority: 3, lat: 15.3765, lng: 44.1815, keywords: ['مستشفي ازال', 'ازال']),
  SanaaPlace(label: 'مستشفى اليمن السعيد', priority: 3, lat: 15.3175, lng: 44.2095, keywords: ['اليمن السعيد']),
  SanaaPlace(label: 'مستشفى القدس', priority: 3, lat: 15.3445, lng: 44.2115, keywords: ['مستشفي القدس']),
  SanaaPlace(label: 'مستشفى يوني ماكس', priority: 3, lat: 15.3105, lng: 44.1895, keywords: ['يوني ماكس', 'يونماكس']),
  SanaaPlace(label: 'باب اليمن', priority: 3, lat: 15.3500, lng: 44.2155, keywords: ['باب اليمن']),
  SanaaPlace(label: 'باب الشعوب', priority: 3, lat: 15.3605, lng: 44.2155, keywords: ['باب الشعوب']),
  SanaaPlace(label: 'سوق علي محسن', priority: 3, lat: 15.3612, lng: 44.1782, keywords: ['سوق علي محسن', 'علي محسن', 'سوق علي']),
  SanaaPlace(label: 'سوق السمك', priority: 3, lat: 15.3545, lng: 44.1865, keywords: ['سوق السمك']),
  SanaaPlace(label: 'سوق القبة', priority: 3, lat: 15.3532, lng: 44.2095, keywords: ['سوق القبه', 'القبه']),
  SanaaPlace(label: 'سوق عنقاد', priority: 3, lat: 15.3595, lng: 44.2015, keywords: ['عنقاد']),
  SanaaPlace(label: 'المركز الليبي / سيتي ماكس', priority: 3, lat: 15.3178, lng: 44.1932, keywords: ['سيتي ماكس', 'المركز الليبي', 'الليبي', 'المدينه الليبيه']),
  SanaaPlace(label: 'صنعاء مول', priority: 3, lat: 15.3265, lng: 44.1965, keywords: ['صنعاء مول']),
  SanaaPlace(label: 'فندق شيراتون', priority: 3, lat: 15.3485, lng: 44.2345, keywords: ['شرتون', 'شيراتون', 'جوله شرتون']),
  SanaaPlace(label: 'فندق موفنبيك', priority: 3, lat: 15.3452, lng: 44.2295, keywords: ['موفنبيك']),
  SanaaPlace(label: 'ميدان السبعين', priority: 3, lat: 15.3228, lng: 44.2062, keywords: ['ميدان السبعين', 'جامع الصالح', 'السبعين']),
  SanaaPlace(label: 'ميدان التحرير', priority: 3, lat: 15.3545, lng: 44.2065, keywords: ['ميدان التحرير', 'التحرير']),
  SanaaPlace(label: 'شارع المطار / الرحبة', priority: 3, lat: 15.4763, lng: 44.2197, keywords: ['مطار صنعاء', 'شارع المطار', 'المطار', 'الرحبه']),
  SanaaPlace(label: 'البليلي', priority: 3, lat: 15.3422, lng: 44.2108, keywords: ['البليلي', 'سوق البليلي']),
  SanaaPlace(label: 'الحثيلي', priority: 3, lat: 15.3012, lng: 44.1875, keywords: ['الحثيلي', 'جوله الحثيلي']),
  SanaaPlace(label: 'السنينة', priority: 3, lat: 15.3565, lng: 44.1682, keywords: ['السنينه', 'سنينه']),
  SanaaPlace(label: 'وزارة العدل', priority: 3, lat: 15.3605, lng: 44.1975, keywords: ['وزاره العدل', 'شارع العدل', 'العدل']),
  SanaaPlace(label: 'أبراج حدة', priority: 3, lat: 15.3210, lng: 44.1912, keywords: ['برج حده', 'ابراج حده']),
  SanaaPlace(label: 'المدينة السكنية', priority: 3, lat: 15.3092, lng: 44.1915, keywords: ['المدينه السكنيه', 'السكنيه']),
  SanaaPlace(label: 'فج عطان', priority: 3, lat: 15.3292, lng: 44.1725, keywords: ['فج عطان', 'عطان']),
  SanaaPlace(label: 'نقم', priority: 3, lat: 15.3568, lng: 44.2368, keywords: ['نقم', 'جبل نقم', 'سوق نقم']),
  SanaaPlace(label: 'جسر الصداقة', priority: 3, lat: 15.3492, lng: 44.1942, keywords: ['جسر الصداقه', 'الصداقه']),
  SanaaPlace(label: 'بريد التحرير', priority: 3, lat: 15.3538, lng: 44.2052, keywords: ['بريد التحرير']),

  // ================= Priority 2: Specific Streets =================
  SanaaPlace(label: 'شارع حدة', priority: 2, lat: 15.3260, lng: 44.1935, keywords: ['شارع حده', 'حده التجاري', 'حده السكني']),
  SanaaPlace(label: 'الستين الغربي', priority: 2, lat: 15.3540, lng: 44.1735, keywords: ['الستين الغربي', 'شارع الستين الغربي']),
  SanaaPlace(label: 'الستين الجنوبي', priority: 2, lat: 15.3145, lng: 44.1815, keywords: ['الستين الجنوبي', 'شارع الستين الجنوبي']),
  SanaaPlace(label: 'الستين الشمالي', priority: 2, lat: 15.3880, lng: 44.1845, keywords: ['الستين الشمالي', 'شارع الستين الشمالي']),
  SanaaPlace(label: 'شارع الستين', priority: 2, lat: 15.3495, lng: 44.1765, keywords: ['شارع الستين', 'الستين']),
  SanaaPlace(label: 'شارع الخمسين', priority: 2, lat: 15.2795, lng: 44.1975, keywords: ['شارع الخمسين', 'الخمسين']),
  SanaaPlace(label: 'شارع الثلاثين', priority: 2, lat: 15.3745, lng: 44.1655, keywords: ['شارع الثلاثين', 'الثلاثين']),
  SanaaPlace(label: 'شارع الأربعين', priority: 2, lat: 15.3655, lng: 44.2385, keywords: ['شارع الاربعين', 'الاربعين']),
  SanaaPlace(label: 'شارع عشرين', priority: 2, lat: 15.3442, lng: 44.1842, keywords: ['شارع عشرين', 'شارع 20']),
  SanaaPlace(label: 'شارع تعز', priority: 2, lat: 15.3142, lng: 44.2192, keywords: ['شارع تعز']),
  SanaaPlace(label: 'شارع خولان', priority: 2, lat: 15.3315, lng: 44.2285, keywords: ['شارع خولان', 'خولان']),
  SanaaPlace(label: 'شارع مأرب', priority: 2, lat: 15.3825, lng: 44.2355, keywords: ['شارع مارب', 'مارب']),
  SanaaPlace(label: 'شارع الحديدة', priority: 2, lat: 15.3485, lng: 44.1555, keywords: ['شارع الحديده', 'خط الحديده']),
  SanaaPlace(label: 'شارع الزبيري', priority: 2, lat: 15.3465, lng: 44.1985, keywords: ['شارع الزبيري', 'الزبيري']),
  SanaaPlace(label: 'شارع هائل', priority: 2, lat: 15.3478, lng: 44.1885, keywords: ['شارع هايل', 'هايل']),
  SanaaPlace(label: 'شارع الدائري', priority: 2, lat: 15.3520, lng: 44.1895, keywords: ['شارع الدايري', 'الدايري', 'دايري']),
  SanaaPlace(label: 'شارع الرباط', priority: 2, lat: 15.3578, lng: 44.1825, keywords: ['شارع الرباط', 'الرباط']),
  SanaaPlace(label: 'شارع القاهرة', priority: 2, lat: 15.3512, lng: 44.1932, keywords: ['شارع القاهره', 'القاهره']),
  SanaaPlace(label: 'شارع بغداد', priority: 2, lat: 15.3398, lng: 44.1872, keywords: ['شارع بغداد', 'بغداد']),
  SanaaPlace(label: 'شارع الجزائر', priority: 2, lat: 15.3375, lng: 44.1975, keywords: ['شارع الجزائر', 'الجزائر', 'شارع الجزاير', 'الجزاير']),
  SanaaPlace(label: 'شارع تونس', priority: 2, lat: 15.3685, lng: 44.1955, keywords: ['شارع تونس', 'تونس']),
  SanaaPlace(label: 'شارع مازدا', priority: 2, lat: 15.3845, lng: 44.2065, keywords: ['شارع مازدا', 'مازدا']),
  SanaaPlace(label: 'شارع بيروت', priority: 2, lat: 15.3242, lng: 44.1905, keywords: ['شارع بيروت', 'بيروت']),
  SanaaPlace(label: 'شارع الزراعة', priority: 2, lat: 15.3618, lng: 44.1995, keywords: ['شارع الزراعه', 'الزراعه']),
  SanaaPlace(label: 'شارع صخر', priority: 2, lat: 15.3422, lng: 44.1945, keywords: ['شارع صخر', 'صخر']),
  SanaaPlace(label: 'شارع الرقاص', priority: 2, lat: 15.3492, lng: 44.1875, keywords: ['شارع الرقاص', 'الرقاص']),
  SanaaPlace(label: 'شارع مجاهد', priority: 2, lat: 15.3418, lng: 44.2022, keywords: ['شارع مجاهد', 'مجاهد']),
  SanaaPlace(label: 'شارع بينون', priority: 2, lat: 15.3022, lng: 44.2125, keywords: ['شارع بينون', 'بينون']),
  SanaaPlace(label: 'شارع بيحان', priority: 2, lat: 15.3095, lng: 44.2102, keywords: ['شارع بيحان', 'بيحان']),
  SanaaPlace(label: 'شارع المقالح', priority: 2, lat: 15.2935, lng: 44.2102, keywords: ['شارع المقالح', 'المقالح']),
  SanaaPlace(label: 'شارع إيران', priority: 2, lat: 15.3175, lng: 44.1862, keywords: ['شارع ايران', 'ايران']),
  SanaaPlace(label: 'شارع النصر', priority: 2, lat: 15.3772, lng: 44.2295, keywords: ['شارع النصر']),
  SanaaPlace(label: 'شارع القيادة', priority: 2, lat: 15.3652, lng: 44.2095, keywords: ['شارع القياده', 'القياده']),
  SanaaPlace(label: 'شارع التلفزيون', priority: 2, lat: 15.3862, lng: 44.2005, keywords: ['شارع التلفزيون', 'التلفزيون']),
  SanaaPlace(label: 'شارع السفينة', priority: 2, lat: 15.3792, lng: 44.2145, keywords: ['شارع السفينه', 'السفينه']),
  SanaaPlace(label: 'شارع 16', priority: 2, lat: 15.3455, lng: 44.1825, keywords: ['شارع 16', 'شارع سته عشر']),
  SanaaPlace(label: 'شارع 14 أكتوبر', priority: 2, lat: 15.3215, lng: 44.1845, keywords: ['14 اكتوبر', 'اكتوبر']),
  SanaaPlace(label: 'شارع 22 مايو', priority: 2, lat: 15.3025, lng: 44.2065, keywords: ['22 مايو', 'شارع مايو']),
  SanaaPlace(label: 'شارع 24', priority: 2, lat: 15.2865, lng: 44.2045, keywords: ['شارع 24', 'شارع اربعه وعشرين']),
  SanaaPlace(label: 'شارع 45', priority: 2, lat: 15.2768, lng: 44.2225, keywords: ['شارع 45']),
  SanaaPlace(label: 'شارع جمال', priority: 2, lat: 15.3518, lng: 44.2068, keywords: ['شارع جمال']),
  SanaaPlace(label: 'شارع علي عبدالمغني', priority: 2, lat: 15.3548, lng: 44.2058, keywords: ['علي عبدالمغني', 'عبدالمغني']),
  SanaaPlace(label: 'شارع القصر', priority: 2, lat: 15.3522, lng: 44.2115, keywords: ['شارع القصر', 'القصر الجمهوري']),
  SanaaPlace(label: 'شارع صفر', priority: 2, lat: 15.3532, lng: 44.2025, keywords: ['شارع صفر']),
  SanaaPlace(label: 'شارع الكويت', priority: 2, lat: 15.3555, lng: 44.1905, keywords: ['شارع الكويت']),
  SanaaPlace(label: 'شارع السلام', priority: 2, lat: 15.3595, lng: 44.2115, keywords: ['شارع السلام']),
  SanaaPlace(label: 'شارع الاختبار / الحصبة', priority: 2, lat: 15.3865, lng: 44.2055, keywords: ['شارع الاختبار', 'الاختبار']),

  // ================= Priority 1: Major Neighborhoods & Districts =================
  SanaaPlace(label: 'حي حدة', priority: 1, lat: 15.3186, lng: 44.1885, keywords: ['حده', 'حي حده', 'قريه حده']),
  SanaaPlace(label: 'حي الأصبحي', priority: 1, lat: 15.2925, lng: 44.2098, keywords: ['الاصبحي', 'اصبحي', 'حي الاصبحي']),
  SanaaPlace(label: 'بيت بوس', priority: 1, lat: 15.2865, lng: 44.1912, keywords: ['بيت بوس', 'بوس']),
  SanaaPlace(label: 'الحصبة', priority: 1, lat: 15.3832, lng: 44.2045, keywords: ['الحصبه', 'حصبه']),
  SanaaPlace(label: 'سعوان', priority: 1, lat: 15.3712, lng: 44.2442, keywords: ['سعوان']),
  SanaaPlace(label: 'الجراف', priority: 1, lat: 15.3932, lng: 44.2065, keywords: ['الجراف', 'الجراف الغربي', 'الجراف الشرقي']),
  SanaaPlace(label: 'شملان', priority: 1, lat: 15.3885, lng: 44.1565, keywords: ['شملان']),
  SanaaPlace(label: 'شميلة', priority: 1, lat: 15.3050, lng: 44.2195, keywords: ['شميله', 'الشميله']),
  SanaaPlace(label: 'الحي السياسي', priority: 1, lat: 15.3358, lng: 44.1912, keywords: ['الحي السياسي', 'السياسي']),
  SanaaPlace(label: 'مذبح', priority: 1, lat: 15.3635, lng: 44.1720, keywords: ['مذبح']),
  SanaaPlace(label: 'الصافية', priority: 1, lat: 15.3418, lng: 44.2148, keywords: ['الصافيه', 'صافيه']),
  SanaaPlace(label: 'دارس', priority: 1, lat: 15.4325, lng: 44.2085, keywords: ['دارس', 'سوق دارس']),
  SanaaPlace(label: 'دار سلم', priority: 1, lat: 15.2665, lng: 44.2210, keywords: ['دار سلم', 'دارسلم']),
  SanaaPlace(label: 'حزيز', priority: 1, lat: 15.2450, lng: 44.2280, keywords: ['حزيز', 'سوق حزيز']),
  SanaaPlace(label: 'النهضة', priority: 1, lat: 15.3882, lng: 44.1872, keywords: ['النهضه', 'حي النهضه']),
  SanaaPlace(label: 'عصر', priority: 1, lat: 15.3490, lng: 44.1652, keywords: ['عصر', 'حي عصر']),
  SanaaPlace(label: 'شعوب', priority: 1, lat: 15.3685, lng: 44.2215, keywords: ['شعوب', 'حي شعوب']),
  SanaaPlace(label: 'الروضة', priority: 1, lat: 15.4145, lng: 44.2235, keywords: ['الروضه', 'روضه']),
  SanaaPlace(label: 'بني الحارث', priority: 1, lat: 15.4355, lng: 44.2215, keywords: ['بني الحارث']),
  SanaaPlace(label: 'بني حوات', priority: 1, lat: 15.4485, lng: 44.2175, keywords: ['بني حوات', 'حوات']),
  SanaaPlace(label: 'صنعاء القديمة', priority: 1, lat: 15.3547, lng: 44.2155, keywords: ['صنعاء القديمه', 'القديمه']),
  SanaaPlace(label: 'معين', priority: 1, lat: 15.3585, lng: 44.1795, keywords: ['معين', 'حي معين']),
  SanaaPlace(label: 'حي الوحدة', priority: 1, lat: 15.3395, lng: 44.1945, keywords: ['حي الوحده']),
  SanaaPlace(label: 'حي السبعين', priority: 1, lat: 15.3185, lng: 44.2065, keywords: ['حي السبعين']),
  SanaaPlace(label: 'حي الشباب', priority: 1, lat: 15.3745, lng: 44.1845, keywords: ['حي الشباب']),
  SanaaPlace(label: 'حي الأعناب', priority: 1, lat: 15.3805, lng: 44.1915, keywords: ['الاعناب', 'اعناب']),
  SanaaPlace(label: 'حي القاع', priority: 1, lat: 15.3505, lng: 44.1985, keywords: ['القاع', 'حي القاع']),
  SanaaPlace(label: 'المدينة السياحية', priority: 1, lat: 15.3025, lng: 44.1865, keywords: ['المدينه السياحيه', 'السياحيه']),
  SanaaPlace(label: 'بيت معياد', priority: 1, lat: 15.3135, lng: 44.2095, keywords: ['بيت معياد', 'معياد']),
  SanaaPlace(label: 'بيت عذران', priority: 1, lat: 15.3385, lng: 44.1565, keywords: ['بيت عذران', 'عذران']),
  SanaaPlace(label: 'ذهبان', priority: 1, lat: 15.4185, lng: 44.1825, keywords: ['ذهبان']),
  SanaaPlace(label: 'ضلاع همدان', priority: 1, lat: 15.4025, lng: 44.1325, keywords: ['ضلاع', 'همدان']),
  SanaaPlace(label: 'الصباحة', priority: 1, lat: 15.3445, lng: 44.1225, keywords: ['الصباحه', 'صباحه']),
  SanaaPlace(label: 'بني مطر / متنة', priority: 1, lat: 15.3215, lng: 44.0855, keywords: ['بني مطر', 'متنه']),
  SanaaPlace(label: 'ارتل', priority: 1, lat: 15.2745, lng: 44.1845, keywords: ['ارتل', 'ارطل']),
  SanaaPlace(label: 'سواد حنش', priority: 1, lat: 15.3665, lng: 44.1745, keywords: ['سواد حنش', 'حنش']),
  SanaaPlace(label: 'بئر عبيد', priority: 1, lat: 15.3485, lng: 44.2225, keywords: ['بير عبيد']),
  SanaaPlace(label: 'صرف', priority: 1, lat: 15.4155, lng: 44.2625, keywords: ['صرف', 'جوله صرف']),
  SanaaPlace(label: 'هبرة', priority: 1, lat: 15.3765, lng: 44.2195, keywords: ['هبره']),
  SanaaPlace(label: 'الأبجر', priority: 1, lat: 15.3615, lng: 44.2265, keywords: ['الابجر', 'ابجر']),
  SanaaPlace(label: 'السائلة', priority: 1, lat: 15.3555, lng: 44.2115, keywords: ['السايله']),
  SanaaPlace(label: 'الكميم', priority: 1, lat: 15.3185, lng: 44.1965, keywords: ['الكميم']),
  SanaaPlace(label: 'الأمناء', priority: 1, lat: 15.3235, lng: 44.1855, keywords: ['الامناء']),
  SanaaPlace(label: 'جدر', priority: 1, lat: 15.4425, lng: 44.1965, keywords: ['جدر']),
  SanaaPlace(label: 'الحافة', priority: 1, lat: 15.3665, lng: 44.2255, keywords: ['الحافه']),
  SanaaPlace(label: 'المساجد', priority: 1, lat: 15.3325, lng: 44.1355, keywords: ['المساجد']),
  SanaaPlace(label: 'وادي ظهر / دار الحجر', priority: 1, lat: 15.4435, lng: 44.1245, keywords: ['وادي ظهر', 'دار الحجر']),
  SanaaPlace(label: 'السواد', priority: 1, lat: 15.2585, lng: 44.2235, keywords: ['السواد', 'سواد']),
];
