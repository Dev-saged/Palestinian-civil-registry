import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../data/queries.dart';
import '../../data/registry_controller.dart';
import '../../data/registry_repository.dart';
import '../../data/serial.dart';
import '../common/people.dart';
import '../deceased/deceased_page.dart';
import '../motion/animated_number.dart';
import '../motion/staggered.dart';

/// الإحصاءات (`_build_stats` + المتقدمة): تُحسب مرة في الخلفية وتُحفظ، فلا تُعاد
/// إلا إن تغيّرت القاعدة أو طلبت التحديث.
class StatsPage extends StatefulWidget {
  const StatsPage({super.key, required this.controller});

  final RegistryController controller;

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  Stats? _s;
  String? _err;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool force = false}) async {
    final c = widget.controller;
    if (!c.hasDatabase) return;
    if (!force) {
      final cached = c.store.cached('cache:stats', c.fingerprint);
      if (cached != null) {
        setState(() => _s = statsFromJson(cached));
        return;
      }
    }
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final s = await c.run(Q.stats);
      c.store.putCache('cache:stats', c.fingerprint, statsToJson(s));
      if (mounted) setState(() => _s = s);
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = widget.controller;
    if (!c.hasDatabase) {
      return const EmptyState(
        title: 'الإحصاءات',
        hint: 'التوزيع حسب الجنس والمحافظة والأعمار، وأكبر العائلات. اختر ملف القاعدة أولاً من شاشة البحث.',
      );
    }
    if (_busy) return const WorkingLine('يحسب الإحصاءات على كل السجلات — دقيقة أو أكثر، مرة واحدة فقط.');
    if (_err != null) {
      return EmptyState(title: 'تعذّر الحساب', hint: _err!, action: 'أعد المحاولة', onAction: () => _load(force: true));
    }
    final s = _s;
    if (s == null) return const SizedBox.shrink();
    final dead = s.dead.where((x) => x.label == 'متوفى').fold<int>(0, (a, x) => a + x.n);
    var i = 0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        StaggeredEntrance(
          index: i++,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('الأشخاص في السجل', style: t.textTheme.labelLarge),
              AnimatedNumber(value: s.persons, style: t.textTheme.displaySmall),
              const SizedBox(height: 4),
              Text('${fmtNum(s.relations)} علاقة مسجّلة', style: t.textTheme.bodySmall),
            ],
          ),
        ),
        const SizedBox(height: 16),
        StaggeredEntrance(
          index: i++,
          child: OutlinedButton(
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => DeceasedPage(controller: c))),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            child: Text('قسم المتوفين — ${fmtNum(dead)}'),
          ),
        ),
        _Bars(title: 'الجنس', items: s.sex, index: i++),
        _Bars(title: 'الحالة', items: s.dead, index: i++),
        _Bars(title: 'المحافظات', items: s.gov, index: i++),
        _Bars(title: 'أكبر العائلات', items: s.families, index: i++),
        _Bars(title: 'الفئات العمرية', items: s.ages, index: i++),
        _Bars(title: 'المواليد حسب العقد', items: s.decades, index: i++),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () => _load(force: true),
          style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          child: const Text('أعد الحساب'),
        ),
      ],
    );
  }
}

/// أعمدة أفقية: الاسم، الشريط، العدد. أطول شريط = أكبر قيمة.
class _Bars extends StatelessWidget {
  const _Bars({required this.title, required this.items, required this.index});

  final String title;
  final List<Count> items;
  final int index;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final b = context.brand;
    final t = Theme.of(context);
    final max = items.map((e) => e.n).reduce((a, c) => a > c ? a : c).clamp(1, 1 << 62);
    return StaggeredEntrance(
      index: index,
      child: Padding(
        padding: const EdgeInsets.only(top: 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: t.textTheme.titleMedium),
            const SizedBox(height: 10),
            for (final e in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 110,
                      child: Text(e.label, style: t.textTheme.bodySmall, overflow: TextOverflow.ellipsis),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: e.n / max,
                          minHeight: 8,
                          color: t.colorScheme.primary,
                          backgroundColor: b.line,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 76,
                      child: LtrNumber(fmtNum(e.n), style: t.textTheme.labelMedium),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
