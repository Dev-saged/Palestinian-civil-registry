import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../data/queries.dart';
import '../../data/registry_controller.dart';
import '../../data/registry_repository.dart';
import '../../data/serial.dart';
import '../common/people.dart';
import '../icons/app_icons.dart';
import '../motion/press_scale.dart';

/// جودة البيانات (`_quality_steps`): العلاقات اليتيمة، الحقول الناقصة، التكرار،
/// وخانة التحقق — كل حالة قابلة للعرض تفتح سجلاتها.
class QualityPage extends StatefulWidget {
  const QualityPage({super.key, required this.controller});

  final RegistryController controller;

  @override
  State<QualityPage> createState() => _QualityPageState();
}

class _QualityPageState extends State<QualityPage> {
  List<QualitySection>? _q;
  String? _err;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final c = widget.controller;
    final cached = c.hasDatabase ? c.store.cached('cache:quality', c.fingerprint) : null;
    if (cached != null) _q = qualityFromJson(cached);
  }

  Future<void> _run() async {
    final c = widget.controller;
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final q = await c.run(Q.quality);
      c.store.putCache('cache:quality', c.fingerprint, qualityToJson(q));
      if (mounted) setState(() => _q = q);
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = context.brand;
    final t = Theme.of(context);
    final c = widget.controller;
    if (!c.hasDatabase) {
      return const EmptyState(
        title: 'جودة البيانات',
        hint: 'العلاقات اليتيمة والحقول الناقصة والمعرّفات المكررة، كل حالة بسجلاتها. اختر ملف القاعدة أولاً من شاشة البحث.',
      );
    }
    if (_busy) return const WorkingLine('يفحص كل السجلات والعلاقات — قد يأخذ بضع دقائق، مرة واحدة فقط.');
    final q = _q;
    if (q == null) {
      return EmptyState(
        title: _err == null ? 'فحص الجودة' : 'تعذّر الفحص',
        hint: _err ?? 'يمرّ على كل السجلات ويحفظ النتيجة، فلا يُعاد إلا إن طلبت.',
        action: 'ابدأ الفحص',
        onAction: _run,
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        for (final s in q) ...[
          Text(s.title, style: t.textTheme.titleMedium),
          const SizedBox(height: 6),
          for (final (i, it) in s.items.indexed) ...[
            if (i > 0) Divider(height: 1, color: b.line),
            _Row(
              it: it,
              onTap: it.kind == null || it.n == 0
                  ? null
                  : () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => _SamplePage(controller: c, kind: it.kind!, title: it.label))),
            ),
          ],
          const SizedBox(height: 24),
        ],
        TextButton(
          onPressed: _run,
          style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          child: const Text('أعد الفحص'),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.it, this.onTap});
  final QualityItem it;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final b = context.brand;
    final t = Theme.of(context);
    final pct = it.of == null || it.of == 0 ? null : it.n * 100 / it.of!;
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(child: Text(it.label, style: t.textTheme.bodyMedium)),
          LtrNumber(fmtNum(it.n), style: t.textTheme.titleMedium),
          if (pct != null) ...[
            const SizedBox(width: 8),
            SizedBox(
              width: 56,
              child: LtrNumber('${pct.toStringAsFixed(pct < 1 ? 2 : 1)}%',
                  style: t.textTheme.labelSmall),
            ),
          ],
          if (onTap != null) AppIcon(AppIconData.chevron, size: 16, color: b.mute),
        ],
      ),
    );
    return onTap == null ? row : PressScale(onTap: onTap!, child: row);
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
    final got = await widget.controller.run(Q.qualitySample(widget.kind, _people.length));
    if (!mounted) return;
    setState(() {
      _people.addAll(got);
      _end = got.length < 100;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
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
      );
}
