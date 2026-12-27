import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../data/queries.dart';
import '../../data/registry_controller.dart';
import '../../data/registry_repository.dart';
import '../common/people.dart';
import '../icons/app_icons.dart';
import '../motion/staggered.dart';
import '../v35/kit.dart';

/// «جودة البيانات» كما في v3.5: حلقة المؤشّر من 100 وحكمها، ثم بلاطات المشاكل
/// (كل بلاطة تفتح سجلاتها)، ثم توفّر الوالدين، ثم أكواد العلاقات.
class QualityPage extends StatefulWidget {
  const QualityPage({super.key, required this.controller});

  final RegistryController controller;

  @override
  State<QualityPage> createState() => _QualityPageState();
}

class _QualityPageState extends State<QualityPage> {
  Map<String, Object?>? _q;
  String? _err;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final c = widget.controller;
    final cached = c.hasDatabase ? c.store.cached('cache:quality2', c.fingerprint) : null;
    if (cached is Map) {
      _q = cached.cast<String, Object?>();
    } else if (c.hasDatabase) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _run());
    }
  }

  Future<void> _run() async {
    final c = widget.controller;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final q = await c.runHeavy(Q.quality, key: 'quality');
      c.store.putCache('cache:quality2', c.fingerprint, q);
      if (mounted) setState(() => _q = q);
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const SectionHead(title: 'جودة البيانات', sub: 'فحص سلامة السجل وعلاقاته'),
          Expanded(child: _body(context)),
        ],
      );

  int _g(String k) => (_q?[k] as num?)?.toInt() ?? 0;
  int _s(String o, String k) => ((_q?[o] as Map?)?[k] as num?)?.toInt() ?? 0;

  void _open(String kind, String title) => Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => _SamplePage(controller: widget.controller, kind: kind, title: title)));

  Widget _body(BuildContext context) {
    final v = context.v;
    final c = widget.controller;
    if (!c.hasDatabase) {
      return const EmptyState(title: 'لا قاعدة بعد', hint: 'اختر ملف القاعدة أولاً من شاشة البحث.');
    }
    if (_busy) {
      return ListView(padding: const EdgeInsets.all(14), children: const [
        V35Card(child: WorkingLine('جارٍ فحص السجل في الخلفية… يُحفظ الناتج فلا يُعاد إلا إن طلبت.')),
      ]);
    }
    final q = _q;
    if (q == null) {
      return EmptyState(
        title: _err == null ? 'فحص الجودة' : 'تعذّر الفحص',
        hint: _err ?? 'يمرّ على كل السجلات ويحفظ النتيجة.',
        action: 'ابدأ الفحص',
        onAction: _run,
      );
    }
    final p = _g('persons'), r = _g('relations');
    final score = RegistryRepository.qualityScore(q);
    final verdict = score >= 90 ? 'ممتازة' : score >= 75 ? 'جيدة' : score >= 55 ? 'مقبولة' : 'تحتاج مراجعة';
    final at = DateTime.fromMillisecondsSinceEpoch(_g('at'));
    var i = 0;

    Widget grid(String title, AppIconData icon, List<Widget> tiles) => Padding(
          padding: const EdgeInsets.only(top: 14),
          child: StaggeredEntrance(
            index: i++,
            child: V35Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CardTitle(title, icon: icon, sub: 'اضغط على أي خانة بسهم لعرض سجلاتها'),
                  const SizedBox(height: 12),
                  for (var k = 0; k < tiles.length; k += 2)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: tiles[k]),
                            const SizedBox(width: 10),
                            Expanded(child: k + 1 < tiles.length ? tiles[k + 1] : const SizedBox()),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
    KpiTile t(String label, int n, int of, String? kind, {bool bad = true}) =>
        KpiTile(label: label, value: n, of: of, bad: bad, onTap: kind == null || n == 0 ? null : () => _open(kind, label));

    final codes = (q['codes'] as List? ?? const []).cast<List>();
    final codeMax = codes.isEmpty ? 1 : (codes.first[1] as num).toInt();

    return RefreshIndicator(
      onRefresh: _run,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 32),
        children: [
          StaggeredEntrance(
            index: i++,
            child: V35Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('جودة البيانات: $verdict',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: v.textStrong)),
                            const SizedBox(height: 6),
                            Text('${fmt(p)} مواطن • ${fmt(r)} علاقة', style: TextStyle(fontSize: 13, color: v.muted)),
                            Text('آخر فحص: ${at.day}/${at.month}/${at.year}، ${at.hour}:${at.minute.toString().padLeft(2, '0')}',
                                style: TextStyle(fontSize: 13, color: v.muted)),
                            const SizedBox(height: 12),
                            ToolButton(onTap: _run, label: 'إعادة الفحص', icon: AppIconData.refresh),
                          ],
                        ),
                      ),
                      ScoreRing(score),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text('المؤشر تقديري: يجمع وزن العلاقات اليتيمة والسجلات المعزولة والحقول الناقصة والمعرّفات المكرّرة.',
                      style: TextStyle(fontSize: 12, color: v.muted, height: 1.5)),
                ],
              ),
            ),
          ),
          grid('مشاكل الارتباط والعلاقات', AppIconData.shield, [
            t('علاقات تشير لشخص غير موجود', _g('orphan_target'), r, null),
            t('علاقات صاحبها غير موجود', _g('orphan_subject'), r, null),
            t('سجلات معزولة بلا علاقات', _g('isolated'), p, 'isolated'),
            t('بلا أب ولا أم مسجّلين', _s('parents', 'neither'), p, 'no_parents'),
            t('معرّفات مكرّرة', _g('dup_ids'), p, 'dup_ids'),
            t('معرّفات فارغة', _g('empty_ids'), p, 'empty_ids'),
            t('أرقام لا تمرّ خانة التحقق', _g('bad_check'), p, 'bad_check'),
          ]),
          grid('اكتمال الحقول', AppIconData.idcard, [
            t('بلا تاريخ ميلاد', _s('fields', 'no_birth'), p, 'no_birth'),
            t('بلا اسم أم', _s('fields', 'no_mother'), p, 'no_mother'),
            t('بلا محافظة', _s('fields', 'no_region'), p, 'no_region'),
            t('بلا جنس', _s('fields', 'no_sex'), p, 'no_sex'),
            t('بلا اسم عائلة', _s('fields', 'no_family'), p, 'no_family'),
            t('متوفون', _s('fields', 'dead'), p, 'dead', bad: false),
          ]),
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: V35Card(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const CardTitle('توفّر بيانات الوالدين', icon: AppIconData.users),
                  const SizedBox(height: 8),
                  StatBar(label: 'الأب والأم معاً', n: _s('parents', 'both_p'), max: p, teal: true),
                  StatBar(label: 'الأب فقط', n: _s('parents', 'father_only'), max: p),
                  StatBar(label: 'الأم فقط', n: _s('parents', 'mother_only'), max: p),
                  StatBar(label: 'لا أحد', n: _s('parents', 'neither'), max: p),
                ],
              ),
            ),
          ),
          if (codes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: V35Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const CardTitle('أكثر أكواد العلاقات استخداماً', icon: AppIconData.stats),
                    const SizedBox(height: 8),
                    for (final cd in codes.take(12))
                      StatBar(label: 'الكود ${cd[0]}', n: (cd[1] as num).toInt(), max: codeMax, teal: true),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SamplePage extends StatefulWidget {
  const _SamplePage({required this.controller, required this.kind, required this.title});
  final RegistryController controller;
  final String kind;
  final String title;

  @override
  State<_SamplePage> createState() => _SamplePageState();
}

class _SamplePageState extends State<_SamplePage> {
  final _people = <Person>[];
  bool _busy = false;
  bool _end = false;

  @override
  void initState() {
    super.initState();
    _more();
  }

  Future<void> _more() async {
    if (_busy || _end) return;
    setState(() => _busy = true);
    final got = await widget.controller.runHeavy(Q.qualitySample(widget.kind, _people.length), key: 'qs:${widget.kind}:${_people.length}');
    if (!mounted) return;
    setState(() {
      _people.addAll(got);
      _end = got.length < 100;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.v.paper,
        body: Column(
          children: [
            SectionHead(
              title: widget.title,
              sub: '${_people.length}${_end ? '' : '+'} سجل',
              onClose: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 32),
                children: [
                  PeopleList(people: _people, controller: widget.controller),
                  if (_busy) const WorkingLine('يحمّل…'),
                  if (!_busy && !_end)
                    TextButton(
                      onPressed: _more,
                      style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      child: const Text('حمّل مئة أخرى'),
                    ),
                  if (_end && _people.isEmpty) const EmptyState(title: 'لا سجلات', hint: 'لا شيء في هذه الحالة.'),
                ],
              ),
            ),
          ],
        ),
      );
}
