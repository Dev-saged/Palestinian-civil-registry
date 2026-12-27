import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../data/queries.dart';
import '../../data/registry_controller.dart';
import '../../data/registry_repository.dart';
import '../common/people.dart';
import '../icons/app_icons.dart';
import '../motion/press_scale.dart';
import '../v35/kit.dart';
import 'tree_diagram.dart';

/// شجرة العائلة بأسلوب «قائمة» في v3.5: رأس زيتي «شجرة عائلة …» وأزرار توسيع/طيّ،
/// وكل شخص بطاقة بحرفه الأول، والزوجات صفوف نحاسية تحته، والفروع تُطوى وتُفتح.
class TreePage extends StatefulWidget {
  const TreePage({super.key, required this.controller, required this.id});

  final RegistryController controller;
  final String id;

  @override
  State<TreePage> createState() => _TreePageState();
}

class _TreePageState extends State<TreePage> {
  bool _fromTop = true;
  // مخطط (الافتراضي كما في الأصل) أو قائمة.
  bool _diagram = true;
  late Future<TreeResult?> _f = _load();
  final _open = <String>{};
  Set<String> _path = {};
  TreeResult? _last;

  Future<TreeResult?> _load() async {
    final r = await widget.controller.run(Q.tree(widget.id, _fromTop, 7));
    if (r != null) {
      _last = r;
      _path = r.path.toSet();
      _open
        ..clear()
        ..addAll(_path);
    }
    // الرأس خارج FutureBuilder: يُعاد بناؤه ليظهر اسم العائلة وعدد الأفراد.
    if (mounted) setState(() {});
    return r;
  }

  void _all(TreeNode n, bool open) {
    if (n.children.isNotEmpty) open ? _open.add(n.person.id) : _open.remove(n.person.id);
    for (final c in n.children) {
      _all(c, open);
    }
  }

  List<TreeNode> _visible(TreeNode n) => [
        n,
        if (_open.contains(n.person.id) || n.depth == 0)
          for (final c in n.children) ..._visible(c),
      ];

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    final r = _last;
    Widget seg(String t, bool on, VoidCallback tap) => PressScale(
          onTap: tap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 42),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: on ? V35.brassLight : Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: on ? V35.brassDeep : Colors.white.withValues(alpha: 0.2)),
            ),
            alignment: Alignment.center,
            child: Text(t,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: on ? V35.onBrass : V35.parch)),
          ),
        );
    return Scaffold(
      backgroundColor: v.paper,
      body: Column(
        children: [
          SectionHead(
            title: r == null ? 'شجرة العائلة' : 'شجرة عائلة ${r.root.person.family}',
            sub: r == null
                ? null
                : '${_fromTop ? 'من الجدّ الأول' : 'من الشخص'}: ${r.root.person.fullName} • ${fmt(r.count)} فرد',
            onClose: () => Navigator.of(context).maybePop(),
            bottom: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                    ),
                    child: Row(children: [
                      seg('مخطط', _diagram, () => setState(() => _diagram = true)),
                      const SizedBox(width: 4),
                      seg('قائمة', !_diagram, () => setState(() => _diagram = false)),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  seg('من الجدّ الأول', _fromTop, () => setState(() {
                        _fromTop = true;
                        _f = _load();
                      })),
                  const SizedBox(width: 8),
                  seg('من الشخص', !_fromTop, () => setState(() {
                        _fromTop = false;
                        _f = _load();
                      })),
                  const SizedBox(width: 8),
                  seg('توسيع الكل', false, () => setState(() => _all(_last!.root, true))),
                  const SizedBox(width: 8),
                  seg('طيّ الكل', false, () => setState(() {
                        _open.clear();
                        _open.addAll(_path);
                      })),
                ],
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<TreeResult?>(
              future: _f,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) return const WorkingLine('يبني الشجرة…');
                if (snap.hasError) return EmptyState(title: 'تعذّر بناء الشجرة', hint: '${snap.error}');
                final t = snap.data;
                if (t == null) return const EmptyState(title: 'تعذّر بناء الشجرة', hint: 'لا سجل بهذا الرقم.');
                if (_diagram) {
                  return TreeDiagram(
                    root: t.root,
                    focusId: t.focusId,
                    path: _path,
                    open: _open,
                    onToggle: (id) => setState(() => _open.contains(id) ? _open.remove(id) : _open.add(id)),
                    onOpen: (id) => openPerson(context, widget.controller, id),
                    title: 'شجرة عائلة ${t.root.person.family}',
                  );
                }
                final rows = _visible(t.root);
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
                  itemCount: rows.length + (t.truncated ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (i == rows.length) {
                      return Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text('الشجرة أكبر من المعروض. افتحها «من الشخص» لترى فرعه كاملاً.',
                            style: TextStyle(fontSize: 12.5, color: v.muted)),
                      );
                    }
                    return _NodeRow(
                      n: rows[i],
                      focus: rows[i].person.id == t.focusId,
                      onPath: _path.contains(rows[i].person.id),
                      open: _open.contains(rows[i].person.id) || rows[i].depth == 0,
                      onToggle: () => setState(() {
                        final id = rows[i].person.id;
                        _open.contains(id) ? _open.remove(id) : _open.add(id);
                      }),
                      onOpen: (id) => openPerson(context, widget.controller, id),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _NodeRow extends StatelessWidget {
  const _NodeRow({
    required this.n,
    required this.focus,
    required this.onPath,
    required this.open,
    required this.onToggle,
    required this.onOpen,
  });

  final TreeNode n;
  final bool focus, onPath, open;
  final VoidCallback onToggle;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    final p = n.person;
    final indent = n.depth.clamp(0, 8) * 12.0;
    final hasKids = n.children.isNotEmpty;
    return Padding(
      padding: EdgeInsetsDirectional.only(start: indent, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PressScale(
            onTap: () => onOpen(p.id),
            child: Container(
              constraints: const BoxConstraints(minHeight: 64),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: v.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: focus ? V35.teal700 : (onPath ? V35.brass : v.line), width: focus ? 2 : 1),
                boxShadow: v.shadow,
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(color: V35.brassLight, borderRadius: BorderRadius.circular(10)),
                    alignment: Alignment.center,
                    child: Text(p.first.isEmpty ? '؟' : p.first.characters.first,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: V35.onBrass)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(p.fullName.isEmpty ? 'بلا اسم' : p.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: v.ink)),
                        Row(
                          children: [
                            Mono(p.id, size: 12, color: v.muted),
                            if (hasKids) Text(' · ${n.children.length} فرع', style: TextStyle(fontSize: 12, color: v.muted)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Pill(p.deceased ? 'متوفى' : 'حي', color: p.deceased ? v.muted : context.v.accentText),
                  if (hasKids && n.depth > 0)
                    IconButton(
                      tooltip: open ? 'اطوِ الفرع' : 'افتح الفرع',
                      onPressed: onToggle,
                      icon: AnimatedRotation(
                        turns: open ? -0.25 : 0.25,
                        duration: const Duration(milliseconds: 200),
                        child: AppIcon(AppIconData.chevron, size: 16, color: v.accentText),
                      ),
                    ),
                ],
              ),
            ),
          ),
          for (final s in n.spouses)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 16, top: 6),
              child: PressScale(
                onTap: () => onOpen(s.id),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 54),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: V35.brassLight.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: V35.brass),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: const BoxDecoration(color: V35.brassLight, shape: BoxShape.circle),
                        alignment: Alignment.center,
                        child: const AppIcon(AppIconData.kinship, size: 15, color: V35.onBrass),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${s.female ? 'زوجة' : 'زوج'}: ${s.fullName}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: v.ink)),
                            Mono(s.id, size: 11.5, color: v.muted),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
