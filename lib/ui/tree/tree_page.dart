import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../data/queries.dart';
import '../../data/registry_controller.dart';
import '../../data/registry_repository.dart';
import '../common/people.dart';
import '../icons/app_icons.dart';
import '../motion/press_scale.dart';
import '../person/person_page.dart';

/// شجرة العائلة من الجدّ الأول نزولاً (`_build_tree`): كل فرع يُطوى ويُفتح، ومسار
/// الشخص إلى الجذر مفتوح ومميَّز، والأزواج تحت كل شخص.
class TreePage extends StatefulWidget {
  const TreePage({super.key, required this.controller, required this.id});

  final RegistryController controller;
  final String id;

  @override
  State<TreePage> createState() => _TreePageState();
}

class _TreePageState extends State<TreePage> {
  bool _fromTop = true;
  late Future<TreeResult?> _f = _load();
  final _open = <String>{};
  Set<String> _path = {};

  Future<TreeResult?> _load() async {
    final r = await widget.controller.run(Q.tree(widget.id, _fromTop, 7));
    if (r != null) {
      _path = r.path.toSet();
      _open
        ..clear()
        ..addAll(_path);
    }
    return r;
  }

  void _toggleTop() => setState(() {
        _fromTop = !_fromTop;
        _f = _load();
      });

  List<TreeNode> _visible(TreeNode n) => [
        n,
        if (_open.contains(n.person.id) || n.depth == 0)
          for (final c in n.children) ..._visible(c),
      ];

  @override
  Widget build(BuildContext context) {
    final b = context.brand;
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('شجرة العائلة'),
        actions: [
          TextButton(
            onPressed: _toggleTop,
            child: Text(_fromTop ? 'من الشخص' : 'من الجدّ الأول'),
          ),
        ],
      ),
      body: FutureBuilder<TreeResult?>(
        future: _f,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const WorkingLine('يبني الشجرة…');
          if (snap.hasError) return EmptyState(title: 'تعذّر بناء الشجرة', hint: '${snap.error}');
          final r = snap.data;
          if (r == null) return const EmptyState(title: 'تعذّر بناء الشجرة', hint: 'لا سجل بهذا الرقم.');
          final rows = _visible(r.root);
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 32),
            itemCount: rows.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
                  child: Text(
                    '${fmtNum(r.count)} شخصاً${r.truncated ? ' — الشجرة أكبر من المعروض، افتح من الشخص لرؤية فرعه' : ''}',
                    style: t.textTheme.bodySmall,
                  ),
                );
              }
              final n = rows[i - 1];
              final focus = n.person.id == r.focusId;
              final onPath = _path.contains(n.person.id);
              final hasKids = n.children.isNotEmpty;
              final isOpen = _open.contains(n.person.id) || n.depth == 0;
              final indent = (n.depth.clamp(0, 10)) * 14.0;
              return Padding(
                padding: EdgeInsetsDirectional.only(start: indent),
                child: Container(
                  decoration: BoxDecoration(
                    border: BorderDirectional(
                      start: BorderSide(color: onPath ? b.accent : b.line, width: onPath ? 2 : 1),
                    ),
                    color: focus ? b.accent.withValues(alpha: 0.10) : null,
                  ),
                  child: PressScale(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) => PersonPage(controller: widget.controller, id: n.person.id))),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 40,
                            height: 40,
                            child: hasKids && n.depth > 0
                                ? IconButton(
                                    tooltip: isOpen ? 'اطوِ' : 'افتح',
                                    padding: EdgeInsets.zero,
                                    onPressed: () => setState(() =>
                                        isOpen ? _open.remove(n.person.id) : _open.add(n.person.id)),
                                    icon: AppIcon(isOpen ? AppIconData.close : AppIconData.add,
                                        size: 16, color: b.mute),
                                  )
                                : null,
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${n.person.first.isEmpty ? n.person.fullName : n.person.first}'
                                  '${n.person.deceased ? ' (متوفى)' : ''}',
                                  style: t.textTheme.bodyLarge?.copyWith(
                                    fontWeight: focus || onPath ? FontWeight.w700 : FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  [
                                    if (n.person.birth.isNotEmpty) n.person.birth,
                                    if (hasKids) '${n.children.length} أبناء',
                                    if (n.spouses.isNotEmpty) 'الزوج/ة: ${n.spouses.map((s) => s.first).join('، ')}',
                                  ].join('  ·  '),
                                  style: t.textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
