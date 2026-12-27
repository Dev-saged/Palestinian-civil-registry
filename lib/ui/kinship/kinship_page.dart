import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../data/queries.dart';
import '../../data/registry_controller.dart';
import '../../data/registry_repository.dart';
import '../common/people.dart';
import '../motion/motion.dart';
import '../motion/press_scale.dart';
import '../motion/staggered.dart';
import '../v35/kit.dart';

/// حاسبة القرابة كما في v3.5: خانتا «الشخص الأول» و«الشخص الثاني» تُملآن بالبحث
/// (اسم أو رقم هوية)، ثم الصلة في الاتجاهين والمسار عبر أقرب سلف مشترك (حتى 12 جيلاً).
class KinshipPage extends StatefulWidget {
  const KinshipPage({super.key, required this.controller, this.initialA = '', this.standalone = false});

  final RegistryController controller;
  final String initialA;

  /// صفحة مستقلة (من بطاقة الشخص) برأس وزر إغلاق.
  final bool standalone;

  @override
  State<KinshipPage> createState() => _KinshipPageState();
}

class _KinshipPageState extends State<KinshipPage> {
  final _q = TextEditingController();
  Person? _a, _b;
  int _slot = 0;
  List<Person> _found = const [];
  KinshipResult? _r;
  String? _err;
  bool _busy = false;

  RegistryController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    if (widget.initialA.isNotEmpty && _c.hasDatabase) {
      _c.run(Q.person(widget.initialA)).then((p) {
        if (mounted && p != null) setState(() {
              _a = p;
              _slot = 1;
            });
      });
    }
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _q.text.trim();
    if (q.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final r = await _c.run(Q.smart(q));
      setState(() => _found = r.people.take(30).toList());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick(Person p) async {
    Haptics.tick(context);
    setState(() {
      if (_slot == 0) {
        _a = p;
      } else {
        _b = p;
      }
      _slot = _slot == 0 ? 1 : 0;
      _found = const [];
      _q.clear();
      _r = null;
    });
    if (_a != null && _b != null) await _compute();
  }

  Future<void> _compute() async {
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final r = await _c.runHeavy(Q.kinship(_a!.id, _b!.id), key: 'kin:${_a!.id}:${_b!.id}');
      if (!mounted) return;
      Haptics.confirm(context);
      setState(() => _r = r);
    } catch (e) {
      setState(() => _err = 'تعذّر الحساب: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    final head = SectionHead(
      title: 'حاسبة القرابة',
      sub: 'أقرب سلف مشترك حتى 12 جيلاً',
      onClose: widget.standalone ? () => Navigator.of(context).maybePop() : null,
    );
    final body = !_c.hasDatabase
        ? const EmptyState(title: 'لا قاعدة بعد', hint: 'اختر ملف القاعدة أولاً من شاشة البحث.')
        : ListView(
            padding: const EdgeInsets.fromLTRB(14, 16, 14, 32),
            children: [
              Text('اختر شخصين لمعرفة صلة القرابة بينهما. اضغط على خانة لتحديد من تريد تغييره.',
                  style: TextStyle(fontSize: 13.5, color: v.muted, height: 1.6)),
              const SizedBox(height: 14),
              _Slot(title: 'الشخص الأول', p: _a, active: _slot == 0, onTap: () => setState(() => _slot = 0)),
              const SizedBox(height: 10),
              _Slot(title: 'الشخص الثاني', p: _b, active: _slot == 1, onTap: () => setState(() => _slot = 1)),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _q,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _search(),
                      decoration: v35Input(context, 'رقم هوية أو اسم الشخص…').copyWith(fillColor: v.card),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PressScale(
                    onTap: _busy ? () {} : _search,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 50, minWidth: 64),
                      decoration: BoxDecoration(color: V35.teal800, borderRadius: BorderRadius.circular(12)),
                      alignment: Alignment.center,
                      child: Text(_busy ? '…' : 'بحث',
                          style: const TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w700)),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final (i, p) in _found.indexed)
                StaggeredEntrance(index: i, child: PersonRow(p: p, onTap: () => _pick(p))),
              if (_err != null) Text(_err!, style: const TextStyle(color: V35.danger)),
              if (_r != null) _Result(r: _r!, controller: _c),
            ],
          );
    return widget.standalone
        ? Scaffold(backgroundColor: v.paper, body: Column(children: [head, Expanded(child: body)]))
        : Column(children: [head, Expanded(child: body)]);
  }
}

class _Slot extends StatelessWidget {
  const _Slot({required this.title, required this.p, required this.active, required this.onTap});
  final String title;
  final Person? p;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    return PressScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: context.motionEnabled ? MotionSpecs.press : Duration.zero,
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: v.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: active ? V35.brass : v.line, width: active ? 2 : 1),
        ),
        child: Row(
          children: [
            if (p != null) ...[Avatar(p!, size: 42), const SizedBox(width: 12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: v.textStrong)),
                  if (p == null)
                    Text('اختر شخصاً بالبحث', style: TextStyle(fontSize: 12.5, color: v.muted))
                  else ...[
                    Text(p!.fullName, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13.5, color: v.ink)),
                    Mono(p!.id, size: 12, color: v.muted),
                  ],
                ],
              ),
            ),
            Text(active ? 'قيد الاختيار' : 'تغيير',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: V35.brassDeep)),
          ],
        ),
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.r, required this.controller});
  final KinshipResult r;
  final RegistryController controller;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    final headline = r.same
        ? 'الرقمان لشخص واحد'
        : r.blood
            ? '${r.a.first} ${r.aIs} لـ${r.b.first}'
            : r.spouse
                ? 'زوجان، بلا صلة دم معروفة'
                : 'لا صلة دم في السجل حتى اثني عشر جيلاً';
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: V35.headGradient,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: V35.brass),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(headline,
                    style: const TextStyle(color: V35.parch, fontSize: 20, fontWeight: FontWeight.w700, height: 1.4)),
                if (r.blood) ...[
                  const SizedBox(height: 6),
                  Text('و${r.b.first} ${r.bIs} لـ${r.a.first}',
                      style: const TextStyle(color: V35.brassLight, fontSize: 15.5, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Text('درجة القرابة: ${r.degree}${r.spouse ? ' — وهما زوجان أيضاً' : ''}',
                      style: TextStyle(color: V35.parch.withValues(alpha: 0.8), fontSize: 13)),
                ],
              ],
            ),
          ),
          if (r.path.isNotEmpty) ...[
            GroupTitle('المسار', r.path.length),
            for (final s in r.path)
              RelItem(
                p: s.person,
                label: s.role == 'lca' ? 'السلف المشترك' : (s.role == 'up' ? 'صعوداً' : 'نزولاً'),
                onTap: () => openPerson(context, controller, s.person.id),
              ),
          ],
          if (!r.blood && !r.same)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text('قد تكون الصلة أبعد، أو أن بعض الآباء غير مسجّلين.',
                  style: TextStyle(fontSize: 12.5, color: v.muted)),
            ),
        ],
      ),
    );
  }
}
