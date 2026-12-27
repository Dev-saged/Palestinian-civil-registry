import 'package:material_ui/material_ui.dart';

import 'brand_config.dart';

/// ألوان العلامة بعد اختيار الوضع؛ تُقرأ من الثيم بدل قيم ثابتة في الواجهات.
@immutable
class BrandColors extends ThemeExtension<BrandColors> {
  const BrandColors({
    required this.card,
    required this.ink,
    required this.mute,
    required this.line,
    required this.accent,
    required this.ok,
    required this.danger,
  });

  final Color card;
  final Color ink;
  final Color mute;
  final Color line;
  final Color accent;
  final Color ok;
  final Color danger;

  @override
  BrandColors copyWith({Color? card, Color? ink, Color? mute, Color? line, Color? accent, Color? ok, Color? danger}) =>
      BrandColors(
        card: card ?? this.card,
        ink: ink ?? this.ink,
        mute: mute ?? this.mute,
        line: line ?? this.line,
        accent: accent ?? this.accent,
        ok: ok ?? this.ok,
        danger: danger ?? this.danger,
      );

  @override
  BrandColors lerp(ThemeExtension<BrandColors>? other, double t) {
    if (other is! BrandColors) return this;
    return BrandColors(
      card: Color.lerp(card, other.card, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      mute: Color.lerp(mute, other.mute, t)!,
      line: Color.lerp(line, other.line, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      ok: Color.lerp(ok, other.ok, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
    );
  }
}

extension BrandColorsX on BuildContext {
  BrandColors get brand => Theme.of(this).extension<BrandColors>()!;
  V35 get v => Theme.of(this).extension<V35>()!;
}

/// رموز واجهة `index.html` v3.5 حرفياً (متغيّرات :root ووضعها الداكن)، ليطابق
/// التطبيق الواجهة الأصلية لوناً بلون: الترويسة الزيتية، النحاس، الورق، البطاقات.
@immutable
class V35 extends ThemeExtension<V35> {
  const V35({
    required this.paper,
    required this.paper2,
    required this.card,
    required this.ink,
    required this.muted,
    required this.line,
    required this.lineStrong,
    required this.textStrong,
    required this.accentText,
    required this.dangerSoft,
  });

  // ثابتة في الوضعين كما في الأصل.
  // حزام شريط الحالة: أغمق من الرأس ليظهر الحدّ.
  static const statusBand = Color(0xFF062321);
  // رأس بطاقة المتوفى في مخطط الشجرة.
  static const deadHead = Color(0xFF66706D);
  static const teal900 = Color(0xFF0B3634);
  static const teal800 = Color(0xFF0E4B47);
  static const teal700 = Color(0xFF12615B);
  static const teal600 = Color(0xFF1C7A72);
  static const brass = Color(0xFFB4863B);
  static const brassLight = Color(0xFFD8B15E);
  static const brassDeep = Color(0xFF8C651F);
  static const onBrass = Color(0xFF231A06);
  static const parch = Color(0xFFF4F1E9);
  static const danger = Color(0xFFA63A34);
  static const male = Color(0xFF1C6EA8);
  static const female = Color(0xFFA23F73);

  final Color paper, paper2, card, ink, muted, line, lineStrong, textStrong, accentText, dangerSoft;

  static const light = V35(
    paper: Color(0xFFF4F1E9),
    paper2: Color(0xFFFBFAF4),
    card: Color(0xFFFFFFFF),
    ink: Color(0xFF16211E),
    muted: Color(0xFF5C6B66),
    line: Color(0x1F122824),
    lineStrong: Color(0x38122824),
    textStrong: Color(0xFF0B3634),
    accentText: Color(0xFF0E4B47),
    dangerSoft: Color(0xFFF3E2E0),
  );

  static const dark = V35(
    paper: Color(0xFF0E1A18),
    paper2: Color(0xFF132220),
    card: Color(0xFF172826),
    ink: Color(0xFFE7EEEB),
    muted: Color(0xFF9DB0AA),
    line: Color(0x1FE7EEEB),
    lineStrong: Color(0x42E7EEEB),
    textStrong: Color(0xFFE7EEEB),
    accentText: Color(0xFF7FD6C4),
    dangerSoft: Color(0xFF3A1F1D),
  );

  /// ظل البطاقات: `--shadow`.
  List<BoxShadow> get shadow => [
        BoxShadow(color: teal900.withValues(alpha: 0.06), blurRadius: 2, offset: const Offset(0, 1)),
        BoxShadow(color: teal900.withValues(alpha: 0.08), blurRadius: 30, offset: const Offset(0, 8)),
      ];

  static const headGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [teal800, teal900],
  );

  static const brassGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [brassLight, brass],
  );

  @override
  V35 copyWith() => this;

  @override
  V35 lerp(ThemeExtension<V35>? other, double t) => t < 0.5 || other is! V35 ? this : other;
}

class AppTheme {
  const AppTheme._();

  static ThemeData build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    Color pick(BrandTone t) => (dark ? t.dark : t.light).toColor();
    final scheme = ColorScheme(
      brightness: brightness,
      primary: pick(BrandConfig.primary),
      onPrimary: pick(BrandConfig.onPrimary),
      secondary: pick(BrandConfig.accent),
      onSecondary: pick(BrandConfig.onPrimary),
      error: pick(BrandConfig.danger),
      onError: pick(BrandConfig.onPrimary),
      surface: pick(BrandConfig.surface),
      onSurface: pick(BrandConfig.ink),
      outline: pick(BrandConfig.line),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: (dark ? V35.dark : V35.light).paper,
      fontFamily: BrandConfig.fontFamily,
      textTheme: _textTheme(pick(BrandConfig.ink), pick(BrandConfig.mute)),
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: pick(BrandConfig.ink),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        toolbarHeight: 64,
      ),
      extensions: [
        dark ? V35.dark : V35.light,
        BrandColors(
          card: pick(BrandConfig.card),
          ink: pick(BrandConfig.ink),
          mute: pick(BrandConfig.mute),
          line: pick(BrandConfig.line),
          accent: pick(BrandConfig.accent),
          ok: pick(BrandConfig.ok),
          danger: pick(BrandConfig.danger),
        ),
      ],
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: pick(BrandConfig.card),
        indicatorColor: scheme.primary.withValues(alpha: 0.14),
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
              color: s.contains(WidgetState.selected) ? scheme.primary : pick(BrandConfig.mute),
            )),
        height: 68,
      ),
    );
  }

  /// أرقام جدولية: رقم الهوية والأعداد تبقى أعمدتها مستقيمة في القوائم والجداول.
  static const List<FontFeature> tabularFigures = [FontFeature.tabularFigures()];

  /// خط الأرقام والهويات كما في الأصل (`.mono`).
  static const mono = 'IBMPlexMono';

  /// سلّم من ستّ درجات واضحة. البطل (`displaySmall` 36) = 2.6 ضعف نص الجسم (14).
  /// ارتفاع سطر الجسم 1.6 — العربية تحتاج فسحة، و1.2 يخنقها.
  static TextTheme _textTheme(Color ink, Color mute) => TextTheme(
        displaySmall: TextStyle(fontSize: 36, height: 1.2, fontWeight: FontWeight.w700, color: ink),
        headlineSmall: TextStyle(fontSize: 24, height: 1.3, fontWeight: FontWeight.w700, color: ink),
        titleLarge: TextStyle(fontSize: 20, height: 1.35, fontWeight: FontWeight.w600, color: ink),
        titleMedium: TextStyle(fontSize: 17, height: 1.4, fontWeight: FontWeight.w600, color: ink),
        bodyLarge: TextStyle(fontSize: 16, height: 1.6, fontWeight: FontWeight.w400, color: ink),
        bodyMedium: TextStyle(fontSize: 14, height: 1.6, fontWeight: FontWeight.w400, color: ink),
        bodySmall: TextStyle(fontSize: 13, height: 1.5, fontWeight: FontWeight.w400, color: mute),
        labelLarge: TextStyle(fontSize: 13, height: 1.4, fontWeight: FontWeight.w600, color: ink),
        labelMedium: TextStyle(fontSize: 12, height: 1.4, fontWeight: FontWeight.w400, color: mute),
        labelSmall: TextStyle(fontSize: 11, height: 1.45, fontWeight: FontWeight.w400, color: mute),
      );
}
