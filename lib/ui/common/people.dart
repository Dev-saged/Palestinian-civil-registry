import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../config/brand_config.dart';
import '../../data/registry_controller.dart';
import '../../data/registry_repository.dart';
import '../motion/press_scale.dart';
import '../motion/staggered.dart';
import '../person/person_page.dart';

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

void openPerson(BuildContext context, RegistryController c, String id) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PersonPage(controller: c, id: id)));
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

/// صف شخص في أي قائمة: شريط لون الجنس، الاسم، الهوية، ثم الميلاد والمكان والأم.
class PersonRow extends StatelessWidget {
  const PersonRow({super.key, required this.p, this.onTap, this.label, this.marked = false});

  final Person p;
  final VoidCallback? onTap;

  /// صلة القرابة في بطاقة الشخص (الأب، ابن، ابن العم…).
  final String? label;

  /// علامة صغيرة: للشخص ملاحظة محفوظة.
  final bool marked;

  @override
  Widget build(BuildContext context) {
    final b = context.brand;
    final t = Theme.of(context);
    final meta = [
      if (p.birth.isNotEmpty) p.age != null ? '${p.birth} (${p.age} سنة)' : p.birth,
      if (p.place.isNotEmpty) p.place,
      if (label == null && p.mother.isNotEmpty) 'الأم: ${p.mother}',
    ].join('  ·  ');
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 4,
            height: 40,
            margin: const EdgeInsetsDirectional.only(end: 12, top: 2),
            decoration: BoxDecoration(
              color: toneColor(context, p.female ? BrandConfig.female : BrandConfig.male),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (label != null)
                  Text(label!, style: t.textTheme.labelMedium?.copyWith(color: b.accent)),
                Row(
                  children: [
                    Expanded(
                      child: Text(p.fullName.isEmpty ? 'بلا اسم مسجّل' : p.fullName,
                          style: t.textTheme.titleMedium),
                    ),
                    if (marked)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(start: 6),
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(color: b.accent, shape: BoxShape.circle),
                        ),
                      ),
                    if (p.deceased)
                      Container(
                        margin: const EdgeInsetsDirectional.only(start: 6),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          border: Border.all(color: b.mute),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text('متوفى', style: t.textTheme.labelSmall),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                LtrNumber(p.id, style: t.textTheme.bodyMedium?.copyWith(color: b.mute)),
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(meta, style: t.textTheme.bodySmall),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    return onTap == null ? row : PressScale(onTap: onTap!, child: row);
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
    final b = context.brand;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < people.length; i++) ...[
          if (i > 0) Divider(height: 1, color: b.line),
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
