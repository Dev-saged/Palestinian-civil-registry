import 'oklch.dart';

/// ألوان زوج [فاتح، داكن] لكل رمز.
class BrandTone {
  const BrandTone(this.light, this.dark);
  final Oklch light;
  final Oklch dark;
}

/// المكان الوحيد للاسم والألوان والخطوط والوحدات والمستودع.
///
/// القيم منقولة حرفياً من `CONFIG.palette` في الواجهة الحالية `static/index.html` v3.5
/// (هوية معتمدة، لا تُخترع من جديد): حبر وورق دافئ، أخضر بترولي، ونحاس.
/// الـhex الأصلي مكتوب بجانب كل لون لأن مخرجات PDF وCanvas تحتاجه كما هو.
class BrandConfig {
  const BrandConfig._();

  static const String appName = 'السجل المدني الفلسطيني';
  static const String tagline = 'بحث وفهرسة السجلات';
  static const String kicker = 'دولة فلسطين — السجل المدني';
  static const String author = 'المهندس ساجد العبادلة';
  static const String githubRepo = 'Dev-saged/Palestinian-civil-registry';
  static const String dbFileName = 'citizenDB.db';
  static const int copyrightYear = 2026;
  static const String currency = '₪';

  /// IBM Plex Sans Arabic مرفق في assets/fonts — بلا إنترنت يبقى الخط كما هو.
  /// (الواجهة القديمة كانت تطلبه من Google Fonts فيسقط لخط النظام بلا إنترنت.)
  static const String? fontFamily = 'IBMPlexSansArabic';

  /// وحدات التطبيق — إطفاء أي مفتاح هنا يُخفي شاشته فعلياً (لا مفاتيح شكلية).
  static const List<String> enabledModules = [
    'search',
    'favorites',
    'kinship',
    'stats',
    'quality',
    'tree',
    'share',
    'system',
    'update',
  ];

  /// 'YYYY-MM-DD' أو null لتعطيل انتهاء الترخيص.
  static const String? licenseExpires = null;

  // --- الألوان ---------------------------------------------------------------
  // الفاتح = قيم index.html كما هي. الداكن = نفس الدرجة اللونية مرفوعة الإضاءة
  // لتبقى نسبة التباين فوق 4.5:1 (يفحصها test/brand_contrast_test.dart).

  /// الأخضر البترولي teal-800 ‏#0E4B47 — اللون الأساسي للعلامة.
  static const BrandTone primary =
      BrandTone(Oklch(0.3749, 0.0594, 188.3), Oklch(0.7900, 0.0700, 187.0));
  static const BrandTone onPrimary =
      BrandTone(Oklch(0.9583, 0.0111, 89.7), Oklch(0.2527, 0.0372, 186.4));

  /// teal-900 ‏#0B3634 — رؤوس البطاقات والشجرة.
  static const BrandTone primaryDeep =
      BrandTone(Oklch(0.3037, 0.0458, 190.5), Oklch(0.8400, 0.0550, 188.0));

  /// teal-600 ‏#1C7A72 — حالة «تمّ».
  static const BrandTone ok =
      BrandTone(Oklch(0.5254, 0.0842, 186.4), Oklch(0.7800, 0.1000, 186.4));

  /// ورق دافئ #F4F1E9، وفي الداكن #082825.
  static const BrandTone surface =
      BrandTone(Oklch(0.9583, 0.0111, 89.7), Oklch(0.2527, 0.0372, 186.4));

  /// #FBFAF4 — السطح الثانوي (شرائح، حقول).
  static const BrandTone surfaceAlt =
      BrandTone(Oklch(0.9842, 0.0080, 98.9), Oklch(0.3037, 0.0458, 190.5));

  /// البطاقة البيضاء #FFFFFF.
  static const BrandTone card =
      BrandTone(Oklch(1.0, 0.0, 89.9), Oklch(0.3300, 0.0400, 188.0));

  /// الحبر #16211E.
  static const BrandTone ink =
      BrandTone(Oklch(0.2361, 0.0166, 176.2), Oklch(0.9583, 0.0111, 89.7));

  /// النص الهادئ #5C6B66.
  static const BrandTone mute =
      BrandTone(Oklch(0.5136, 0.0198, 173.4), Oklch(0.7600, 0.0180, 173.4));

  /// خط الفصل: rgba(18,40,36,.12) تقريباً.
  static const BrandTone line =
      BrandTone(Oklch(0.8900, 0.0090, 180.0), Oklch(0.3900, 0.0260, 188.0));

  /// النحاس #B4863B — اللكنة، وفي الداكن #D8B15E.
  static const BrandTone accent =
      BrandTone(Oklch(0.5344, 0.0978, 77.9), Oklch(0.7784, 0.1114, 84.5));

  /// #A63A34 — الخطر فقط، لا زينة.
  static const BrandTone danger =
      BrandTone(Oklch(0.5015, 0.1437, 26.7), Oklch(0.7400, 0.1300, 26.7));

  // --- ألوان الحالة في الشجرة والعلاقات ---------------------------------------

  /// ذكر #1C6EA8 — يُستعمل مع شكل مختلف دائماً، لا باللون وحده.
  static const BrandTone male =
      BrandTone(Oklch(0.5200, 0.1184, 245.1), Oklch(0.7700, 0.1000, 245.1));

  /// أنثى #A23F73.
  static const BrandTone female =
      BrandTone(Oklch(0.5184, 0.1428, 350.6), Oklch(0.7700, 0.1100, 350.6));
}
