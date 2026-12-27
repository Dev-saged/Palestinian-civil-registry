import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../config/brand_config.dart';
import '../../data/registry_controller.dart';
import '../../data/registry_repository.dart';
import '../motion/press_scale.dart';
import '../motion/staggered.dart';
import '../person/person_page.dart';
import '../v35/kit.dart';

/// رقم بفواصل الآلاف.
String fmtNum(int n) {
  final s = n.toString();
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
    out.write(s[i]);
  }
  return out.toString();
}

Color toneColor(BuildContext context, BrandTone t) =>
    (Theme.of(context).brightness == Brightness.dark ? t.dark : t.light).toColor();

/// بطاقة الشخص ورقةً سفلية كما في الأصل (`.drawer` على الهاتف).
void openPerson(BuildContext context, RegistryController c, String id) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: V35.teal900.withValues(alpha: 0.5),
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.94,
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        child: ScaffoldMessenger(
          child: Scaffold(backgroundColor: Colors.transparent, body: PersonPage(controller: c, id: id)),
        ),
      ),
    ),
  );
}

/// رقم بخط أرقام جدولي داخل عزل LTR، حتى لا ينقلب داخل النص العربي.
class LtrNumber extends StatelessWidget {
  const LtrNumber(this.text, {super.key, this.style});
  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.ltr,
        child: Text(text, style: (style ?? const TextStyle()).copyWith(fontFeatures: AppTheme.tabularFigures)),
      );
}

/// صف شخص في القوائم (المفضلة، المتوفون، الجودة، القرابة) بشكل بطاقة النتيجة.
class PersonRow extends StatelessWidget {
  const PersonRow({super.key, required this.p, this.onTap, this.label, this.marked = false});

  final Person p;
  final VoidCallback? onTap;
  final String? label;
  final bool marked;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    final sub = [
      if (p.birth.isNotEmpty) p.age != null ? '${p.birth} (${p.age})' : p.birth,
      if (p.region.isNotEmpty) p.region,
      if (p.deceased) 'وفاة ${p.death}',
    ].join(' · ');
    final card = Container(
      constraints: const BoxConstraints(minHeight: 78),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: v.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: marked ? V35.brass : v.line),
        boxShadow: v.shadow,
      ),
      child: Row(
        children: [
          Avatar(p, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.fullName.isEmpty ? 'بلا اسم مسجّل' : p.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: v.ink)),
                if (sub.isNotEmpty)
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: v.muted)),
                Mono(p.id, size: 12.5, color: context.v.accentText),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (label != null)
            Pill(label!, color: relColor(label!, p))
          else
            Pill(p.deceased ? 'متوفى' : 'حي', color: p.deceased ? v.muted : context.v.accentText),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: onTap == null ? card : PressScale(onTap: onTap!, child: card),
    );
  }
}

/// قائمة أشخاص مفصولة بخطوط شعرية — لا بطاقات متكررة.
class PeopleList extends StatelessWidget {
  const PeopleList({super.key, required this.people, required this.controller, this.notes = const {}});

  final List<Person> people;
  final RegistryController controller;
  final Set<String> notes;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < people.length; i++) ...[
          StaggeredEntrance(
            index: i,
            child: PersonRow(
              p: people[i],
              marked: notes.contains(people[i].id),
              onTap: () => openPerson(context, controller, people[i].id),
            ),
          ),
        ],
      ],
    );
  }
}

/// حالة فارغة: عنوان وسطر، ومعهما إجراء إن وُجد.
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, required this.hint, this.action, this.onAction});

  final String title;
  final String hint;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(title, style: t.textTheme.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text(hint, style: t.textTheme.bodySmall, textAlign: TextAlign.center),
          if (action != null) ...[
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(minimumSize: const Size(200, 48)),
              child: Text(action!),
            ),
          ],
        ],
      ),
    );
  }
}

/// شريط تقدّم بلا نسبة معروفة لعمليات الحساب الثقيلة (إحصاءات، جودة).
class WorkingLine extends StatelessWidget {
  const WorkingLine(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final b = context.brand;
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(minHeight: 4, backgroundColor: b.line, value: null),
          ),
          const SizedBox(height: 12),
          Text(text, style: t.textTheme.bodySmall, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
