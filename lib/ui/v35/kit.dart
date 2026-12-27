import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../config/brand_config.dart';
import '../../data/registry_repository.dart';
import '../icons/app_icons.dart';
import '../motion/motion.dart';
import '../motion/press_scale.dart';

/// مكوّنات واجهة v3.5 بعد نقلها إلى Flutter: نفس الأشكال والألوان والمقاسات
/// (masthead، smart-card، panel، rcard، qchip، tool-btn، drawer-head، rel-item، kpi، ring).

TextStyle mono(double size, Color color, {FontWeight weight = FontWeight.w400}) => TextStyle(
      fontFamily: AppTheme.mono,
      fontFamilyFallback: const [BrandConfig.fontFamily],
      fontSize: size,
      color: color,
      fontWeight: weight,
      fontFeatures: AppTheme.tabularFigures,
      letterSpacing: 0.3,
      height: 1.3,
    );

/// نص بخط الأرقام داخل عزل LTR.
class Mono extends StatelessWidget {
  const Mono(this.text, {super.key, this.size = 13, this.color, this.weight = FontWeight.w400});
  final String text;
  final double size;
  final Color? color;
  final FontWeight weight;

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.ltr,
        child: Text(text, style: mono(size, color ?? context.v.ink, weight: weight)),
      );
}

/// ختم التطبيق (أيقونة ساجد الأصلية).
class Seal extends StatelessWidget {
  const Seal({super.key, this.size = 44, this.opacity = 1});
  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) => Opacity(
        opacity: opacity,
        child: Image.asset('assets/brand/seal.png', width: size, height: size, filterQuality: FilterQuality.medium,
            semanticLabel: BrandConfig.appName),
      );
}

/// الترويسة الزيتية بحدّها النحاسي (`.masthead`).
class Masthead extends StatelessWidget implements PreferredSizeWidget {
  const Masthead({super.key, required this.onSettings});
  final VoidCallback onSettings;

  @override
  Size get preferredSize => const Size.fromHeight(70);

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      padding: EdgeInsets.fromLTRB(14, top + 10, 14, 10),
      decoration: BoxDecoration(
        gradient: V35.headGradient,
        border: const Border(bottom: BorderSide(color: V35.brass, width: 2)),
        boxShadow: [BoxShadow(color: V35.teal900.withValues(alpha: 0.28), blurRadius: 24, offset: const Offset(0, 4))],
      ),
      child: Row(
        children: [
          const Seal(size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Text(BrandConfig.appName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: V35.parch, fontSize: 19, fontWeight: FontWeight.w700, height: 1.2)),
          ),
          Tooltip(
            message: 'الإعدادات',
            child: PressScale(
              onTap: onSettings,
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                ),
                alignment: Alignment.center,
                child: const AppIcon(AppIconData.settings, size: 22, color: V35.brassLight, semanticLabel: 'الإعدادات'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// رأس الأقسام (إحصاءات، جودة، مفضلة، قرابة، شجرة، بطاقة شخص): نفس تدرّج الترويسة.
class SectionHead extends StatelessWidget {
  const SectionHead({super.key, required this.title, this.sub, this.onClose, this.bottom, this.trailing});
  final String title;
  final String? sub;
  final VoidCallback? onClose;
  final Widget? bottom;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(18, top + 14, 18, 14),
      decoration: const BoxDecoration(
        gradient: V35.headGradient,
        border: Border(bottom: BorderSide(color: V35.brass, width: 2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(color: V35.parch, fontSize: 19, fontWeight: FontWeight.w700, height: 1.3)),
                    if (sub != null) ...[
                      const SizedBox(height: 3),
                      Text(sub!, style: const TextStyle(color: V35.brassLight, fontSize: 12.5, height: 1.4)),
                    ],
                  ],
                ),
              ),
              ?trailing,
              if (onClose != null) CloseX(onTap: onClose!),
            ],
          ),
          if (bottom != null) ...[const SizedBox(height: 12), bottom!],
        ],
      ),
    );
  }
}

class CloseX extends StatelessWidget {
  const CloseX({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: 'إغلاق',
        child: PressScale(
          onTap: onTap,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            ),
            alignment: Alignment.center,
            child: const AppIcon(AppIconData.close, size: 18, color: Colors.white),
          ),
        ),
      );
}

/// بطاقة بيضاء بظل خفيف (`.smart-card` / `.panel` / `.ovl-card`).
class V35Card extends StatelessWidget {
  const V35Card({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.radius = 20});
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: v.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: v.line),
        boxShadow: v.shadow,
      ),
      child: child,
    );
  }
}

/// عنوان بطاقة بأيقونة في مربع مائل للزيتي (`.ph-icon`).
class CardTitle extends StatelessWidget {
  const CardTitle(this.text, {super.key, required this.icon, this.sub, this.color, this.trailing});
  final String text;
  final AppIconData icon;
  final String? sub;
  final Color? color;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: V35.teal800.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: AppIcon(icon, size: 18, color: color ?? v.accentText),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(text, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: color ?? v.textStrong)),
              if (sub != null) Text(sub!, style: TextStyle(fontSize: 12, color: v.muted, height: 1.4)),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

/// زر أدوات النتائج (`.tool-btn`)، والذهبي منه `primary`.
class ToolButton extends StatelessWidget {
  const ToolButton({super.key, required this.onTap, this.label, this.icon, this.primary = false, this.tooltip});
  final VoidCallback? onTap;
  final String? label;
  final AppIconData? icon;
  final bool primary;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    final fg = primary ? V35.onBrass : v.ink;
    final w = PressScale(
      onTap: onTap ?? () {},
      child: Opacity(
        opacity: onTap == null ? 0.5 : 1,
        child: Container(
          constraints: const BoxConstraints(minHeight: 46, minWidth: 46),
          padding: EdgeInsets.symmetric(horizontal: label == null ? 0 : 14),
          decoration: BoxDecoration(
            gradient: primary ? V35.brassGradient : null,
            color: primary ? null : v.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: primary ? V35.brassDeep : v.lineStrong),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) AppIcon(icon!, size: 18, color: fg),
              if (icon != null && label != null) const SizedBox(width: 7),
              if (label != null) Text(label!, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: fg)),
            ],
          ),
        ),
      ),
    );
    return tooltip == null ? w : Tooltip(message: tooltip!, child: w);
  }
}

/// شريحة تصفية بعدّاد (`.qchip`).
class QChip extends StatelessWidget {
  const QChip({super.key, required this.label, required this.on, required this.onTap, this.count});
  final String label;
  final bool on;
  final VoidCallback onTap;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    return PressScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: context.motionEnabled ? MotionSpecs.press : Duration.zero,
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: on ? V35.teal800 : v.card,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: on ? V35.teal900 : v.lineStrong),
        ),
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: on ? Colors.white : v.ink)),
            if (count != null) ...[
              const SizedBox(width: 6),
              Mono('$count', size: 12, color: (on ? Colors.white : v.ink).withValues(alpha: 0.8)),
            ],
          ],
        ),
      ),
    );
  }
}

/// شارة صغيرة مستديرة: «حي»، «متوفى»، صلة القرابة.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.color, this.filled = false});
  final String text;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 3),
        decoration: BoxDecoration(
          color: filled ? color : color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: filled ? 1 : 0.35)),
        ),
        child: Text(text,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: filled ? Colors.white : color, height: 1.3)),
      );
}

Color sexColor(Person p) => p.sex == 'أنثى' ? V35.female : p.sex == 'ذكر' ? V35.male : V35.light.muted;

/// مربع الحرف الأول بلون الجنس (`.rc-av`).
class Avatar extends StatelessWidget {
  const Avatar(this.p, {super.key, this.size = 48});
  final Person p;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: sexColor(p), borderRadius: BorderRadius.circular(size * 0.29)),
        alignment: Alignment.center,
        child: Text(p.first.isEmpty ? '؟' : p.first.characters.first,
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: size * 0.4, height: 1)),
      );
}

/// الاسم مع تظليل الكلمات المطابقة (`mark.hl`).
class HighlightName extends StatelessWidget {
  const HighlightName(this.name, {super.key, this.terms = const [], this.style});
  final String name;
  final List<String> terms;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final base = style ?? const TextStyle();
    final words = name.split(' ');
    return Text.rich(
      TextSpan(children: [
        for (var i = 0; i < words.length; i++) ...[
          if (i > 0) const TextSpan(text: ' '),
          TextSpan(
            text: words[i],
            style: terms.any((t) => t.isNotEmpty && _fold(words[i]).startsWith(t))
                ? base.copyWith(backgroundColor: V35.brassLight.withValues(alpha: 0.38))
                : base,
          ),
        ],
      ]),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: base,
    );
  }

  static String _fold(String s) => s
      .replaceAll(RegExp('[\u064B-\u0652\u0670\u0640]'), '')
      .replaceAll(RegExp('[أإآٱ]'), 'ا')
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه');
}

/// حقل في البطاقة المدنية: العنوان صغير باهت، والقيمة بارزة.
class KvField extends StatelessWidget {
  const KvField(this.label, this.value, {super.key, this.isMono = false});
  final String label;
  final String value;
  final bool isMono;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    final empty = value.isEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 12.5, color: v.muted)),
          const SizedBox(height: 3),
          if (empty)
            Text('—', style: TextStyle(fontSize: 16, color: v.muted))
          else if (isMono)
            Mono(value, size: 16.5, color: v.accentText, weight: FontWeight.w600)
          else
            Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: v.ink)),
        ],
      ),
    );
  }
}

/// عنوان مجموعة العلاقات بخط فاصل وعدّاد (`.rel-group-title`).
class GroupTitle extends StatelessWidget {
  const GroupTitle(this.text, this.count, {super.key});
  final String text;
  final int count;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
      child: Row(
        children: [
          Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: v.textStrong)),
          const SizedBox(width: 8),
          Expanded(child: Container(height: 1, color: v.lineStrong)),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 1),
            decoration: BoxDecoration(color: V35.teal800.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
            child: Mono('$count', size: 11.5, color: v.accentText, weight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// لون شارة الصلة كما في الأصل: الوالدان زيتي، الزوج نحاسي، الأبناء أزرق/وردي، الإخوة رمادي.
Color relColor(String label, Person p) {
  if (label.contains('زوج')) return V35.brassDeep;
  if (label == 'الأب' || label == 'الأم' || label.startsWith('جد')) return V35.teal700;
  if (label.startsWith('ابن') || label.startsWith('ابنة') || label.startsWith('بنت')) {
    return p.female ? V35.female : V35.male;
  }
  return V35.light.muted;
}

/// صفّ قريب (`.rel-item`).
class RelItem extends StatelessWidget {
  const RelItem({super.key, required this.p, required this.label, required this.onTap});
  final Person p;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PressScale(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: v.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: v.line),
          ),
          child: Row(
            children: [
              Avatar(p, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.fullName.isEmpty ? 'بلا اسم مسجّل' : p.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: v.ink)),
                    Mono(p.id, size: 12, color: v.muted),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Pill(label, color: relColor(label, p)),
              if (p.deceased) ...[const SizedBox(width: 6), Pill('متوفى', color: v.muted)],
            ],
          ),
        ),
      ),
    );
  }
}

/// بلاطة مؤشر (`.kpi`): العنوان، الرقم، النسبة وشريطها.
class KpiTile extends StatelessWidget {
  const KpiTile({super.key, required this.label, required this.value, this.of, this.bad = false, this.onTap});
  final String label;
  final int value;
  final int? of;
  final bool bad;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    final pct = of == null || of == 0 ? null : value / of!;
    final tile = Container(
      constraints: const BoxConstraints(minHeight: 118),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: v.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: v.lineStrong),
        boxShadow: v.shadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(label, style: TextStyle(fontSize: 12.5, color: v.ink, height: 1.4))),
              if (onTap != null) AppIcon(AppIconData.chevron, size: 14, color: v.muted),
            ],
          ),
          const SizedBox(height: 6),
          Mono(fmt(value), size: 22, weight: FontWeight.w600, color: bad && value > 0 ? V35.danger : v.accentText),
          if (pct != null) ...[
            Mono('${(pct * 100).toStringAsFixed(pct < 0.01 && pct > 0 ? 2 : 1)}%', size: 12, color: v.muted),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: pct.clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: v.line,
                color: bad ? V35.danger : V35.brass,
              ),
            ),
          ],
        ],
      ),
    );
    return onTap == null ? tile : PressScale(onTap: onTap!, child: tile);
  }
}

/// شريط إحصاء (`.st-bar`): الاسم والعدد ثم مسار ممتلئ بالنحاسي أو الزيتي.
class StatBar extends StatelessWidget {
  const StatBar({super.key, required this.label, required this.n, required this.max, this.teal = false});
  final String label;
  final int n, max;
  final bool teal;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    final f = max == 0 ? 0.0 : n / max;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: v.ink)),
              ),
              Mono(fmt(n), size: 13, color: v.accentText),
            ],
          ),
          const SizedBox(height: 5),
          Container(
            height: 10,
            decoration: BoxDecoration(color: v.line, borderRadius: BorderRadius.circular(20)),
            alignment: AlignmentDirectional.centerStart,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: f),
              duration: context.motionEnabled ? const Duration(milliseconds: 600) : Duration.zero,
              curve: MotionSpecs.enterCurve,
              builder: (_, w, _) => FractionallySizedBox(
                widthFactor: w.clamp(0.0, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    gradient: LinearGradient(
                      colors: teal
                          ? const [Color.fromARGB(255, 15, 107, 99), Color.fromARGB(255, 42, 165, 150)]
                          : const [V35.brass, V35.brassLight],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// حلقة المؤشر (`.ring`).
class ScoreRing extends StatelessWidget {
  const ScoreRing(this.score, {super.key, this.size = 132});
  final int score;
  final double size;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: score / 100),
        duration: context.motionEnabled ? const Duration(milliseconds: 1100) : Duration.zero,
        curve: MotionSpecs.enterCurve,
        builder: (_, f, _) => CustomPaint(
          painter: _RingPainter(f, v.line, V35.brass),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Mono('$score', size: 30, weight: FontWeight.w600, color: v.textStrong),
                Text('من 100', style: TextStyle(fontSize: 11, color: v.muted)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.f, this.bg, this.fg);
  final double f;
  final Color bg, fg;

  @override
  void paint(Canvas canvas, Size s) {
    final r = s.width / 2 - 8;
    final c = Offset(s.width / 2, s.height / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r, p..color = bg);
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, 2 * math.pi * f, false, p..color = fg);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.f != f;
}

String fmt(int n) {
  final s = n.toString();
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
    out.write(s[i]);
  }
  return out.toString();
}

/// حقل إدخال بأسلوب الأصل: خلفية ورقية، حدّ أقوى، زوايا 12.
InputDecoration v35Input(BuildContext context, String hint, {String? label}) {
  final v = context.v;
  OutlineInputBorder b(Color c, [double w = 1.2]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c, width: w));
  return InputDecoration(
    hintText: hint,
    labelText: label,
    hintStyle: TextStyle(color: v.muted.withValues(alpha: 0.8)),
    filled: true,
    fillColor: v.paper2,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    enabledBorder: b(v.lineStrong),
    focusedBorder: b(V35.teal600, 1.8),
    border: b(v.lineStrong),
  );
}
