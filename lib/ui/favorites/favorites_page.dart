import 'package:material_ui/material_ui.dart';

import '../../data/export_service.dart';
import '../../data/queries.dart';
import '../../data/registry_controller.dart';
import '../../data/registry_repository.dart';
import '../common/people.dart';
import '../motion/staggered.dart';

/// المفضلة: من نجّمتهم في بطاقة الشخص، بأحدث إضافة أولاً، مع تصديرهم إلى إكسل.
class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key, required this.controller});

  final RegistryController controller;

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  Future<List<Person>>? _f;

  void _load() {
    final c = widget.controller;
    final ids = [for (final f in c.store.favorites()) f.$1];
    _f = c.hasDatabase && ids.isNotEmpty ? c.run(Q.people(ids)) : Future.value(const []);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = widget.controller;
    return FutureBuilder<List<Person>>(
      future: _f,
      builder: (context, snap) {
        final people = snap.data ?? const <Person>[];
        if (snap.connectionState != ConnectionState.done) return const WorkingLine('يفتح المفضلة…');
        if (people.isEmpty) {
          return const EmptyState(
            title: 'لا مفضلة بعد',
            hint: 'افتح بطاقة أي شخص واضغط النجمة أعلاها لتجده هنا.',
          );
        }
        return RefreshIndicator(
          onRefresh: () async => setState(_load),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              StaggeredEntrance(index: 0, child: Row(
                children: [
                  Expanded(child: Text('${people.length} في المفضلة', style: t.textTheme.titleMedium)),
                  TextButton(
                    onPressed: () async =>
                        ExportService.share(await ExportService.peopleCsv(people, 'المفضلة')),
                    style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                    child: const Text('إلى إكسل'),
                  ),
                ],
              )),
              const SizedBox(height: 8),
              PeopleList(people: people, controller: c, notes: c.store.notedIds()),
            ],
          ),
        );
      },
    );
  }
}
