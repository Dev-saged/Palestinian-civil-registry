import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../core/arabic.dart';
import '../../data/export_service.dart';
import '../../data/queries.dart';
import '../../data/registry_controller.dart';
import '../../data/registry_repository.dart';
import '../common/people.dart';
import '../icons/app_icons.dart';
import '../motion/staggered.dart';
import '../v35/kit.dart';

/// «المفضلة» كما في v3.5: رأس بالعدد، بحث داخل المفضلة، والبطاقات، مع تصديرها.
class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key, required this.controller, this.active = true});

  final RegistryController controller;

  /// التبويب ظاهر الآن؛ عند العودة إليه تُقرأ المفضلة من جديد (التبويبات تبقى حيّة).
  final bool active;

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  Future<List<Person>>? _f;
  final _q = TextEditingController();
  late int _count = widget.controller.store.favorites().length;

  void _load() {
    final c = widget.controller;
    final ids = [for (final f in c.store.favorites()) f.$1];
    _count = ids.length;
    _f = c.hasDatabase && ids.isNotEmpty ? c.run(Q.people(ids)) : Future.value(const []);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(FavoritesPage old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) setState(_load);
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    final c = widget.controller;
    return Column(
      children: [
        SectionHead(
          title: 'المفضلة',
          sub: '$_count في المفضلة',
          trailing: _count == 0
              ? null
              : Padding(
                  padding: const EdgeInsetsDirectional.only(end: 4),
                  child: ToolButton(
                    onTap: () async {
                      final people = await _f ?? const <Person>[];
                      if (people.isEmpty) return;
                      await ExportService.share(await ExportService.peopleCsv(people, 'المفضلة'));
                    },
                    icon: AppIconData.download,
                    primary: true,
                    tooltip: 'تصدير المفضلة',
                  ),
                ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 32),
            children: [
              TextField(
                controller: _q,
                onChanged: (_) => setState(() {}),
                decoration: v35Input(context, 'بحث في المفضلة…').copyWith(
                  fillColor: v.card,
                  prefixIcon: const Padding(
                    padding: EdgeInsetsDirectional.only(start: 12, end: 6),
                    child: AppIcon(AppIconData.search, size: 18, color: V35.brassDeep),
                  ),
                  prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 48),
                ),
              ),
              const SizedBox(height: 14),
              FutureBuilder<List<Person>>(
                future: _f,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) return const WorkingLine('يفتح المفضلة…');
                  final w = fold(_q.text.trim());
                  final people = (snap.data ?? const <Person>[])
                      .where((p) => w.isEmpty || fold(p.fullName).contains(w) || p.id.startsWith(w))
                      .toList();
                  if (people.isEmpty) {
                    return const EmptyState(
                      title: 'لا مفضلة بعد',
                      hint: 'اضغط النجمة على أي سجل — في النتائج أو في بطاقة الشخص — ليظهر هنا.',
                    );
                  }
                  return StaggeredEntrance(
                    index: 0,
                    child: PeopleList(people: people, controller: c, notes: c.store.notedIds()),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
