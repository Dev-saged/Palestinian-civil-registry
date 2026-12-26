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
      scaffoldBackgroundColor: scheme.surface,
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
