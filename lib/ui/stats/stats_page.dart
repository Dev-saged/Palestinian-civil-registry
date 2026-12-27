import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../data/queries.dart';
import '../../data/registry_controller.dart';
import '../../data/registry_repository.dart';
import '../../data/serial.dart';
import '../common/people.dart';
import '../deceased/deceased_page.dart';
import '../icons/app_icons.dart';
import '../motion/press_scale.dart';
import '../motion/staggered.dart';
import '../v35/kit.dart';

/// «لوحة الإحصائيات» كما في v3.5: مؤشّرا المواطنين والعلاقات، ثم بطاقات التوزيع
/// بأشرطة نحاسية وزيتية. تُحسب مرة في الخلفية وتُحفظ.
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
      final s = await c.runHeavy(Q.stats, key: 'stats');
      c.store.putCache('cache:stats', c.fingerprint, statsToJson(s));
      if (mounted) setState(() => _s = s);
    } catch (e) {
      if (mounted) setState(() => _err = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
        children: [
          const SectionHead(title: 'لوحة الإحصائيات', sub: 'تحليل بيانات السجل المدني'),
          Expanded(child: _body(context)),
        ],
      );

  Widget _body(BuildContext context) {
    final v = context.v;
    final c = widget.controller;
    if (!c.hasDatabase) {
      return const EmptyState(title: 'لا قاعدة بعد', hint: 'اختر ملف القاعدة أولاً من شاشة البحث.');
    }
    if (_busy) return const WorkingLine('يحسب الإحصاءات على كل السجلات — مرة واحدة فقط ثم تُحفظ.');
    if (_err != null) {
      return EmptyState(title: 'تعذّر الحساب', hint: _err!, action: 'أعد المحاولة', onAction: () => _load(force: true));
    }
    final s = _s;
    if (s == null) return const SizedBox.shrink();
    final dead = s.dead.where((x) => x.label == 'متوفى').fold<int>(0, (a, x) => a + x.n);
    var i = 0;
    Widget card(String title, AppIconData icon, List<Count> items, {bool teal = false}) {
      if (items.isEmpty) return const SizedBox.shrink();
      final mx = items.map((e) => e.n).reduce((a, b) => a > b ? a : b);
      return Padding(
        padding: const EdgeInsets.only(top: 14),
        child: StaggeredEntrance(
          index: i++,
          child: V35Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CardTitle(title, icon: icon),
                const SizedBox(height: 8),
                for (final e in items) StatBar(label: e.label, n: e.n, max: mx, teal: teal),
              ],
            ),
          ),
        ),
      );
    }

    Widget kpi(String label, int n) => Expanded(
          child: V35Card(
            radius: 16,
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 10),
            child: Column(
              children: [
                Mono(fmt(n), size: 26, weight: FontWeight.w600, color: v.accentText),
                const SizedBox(height: 4),
                Text(label, style: TextStyle(fontSize: 12.5, color: v.muted)),
              ],
            ),
          ),
        );

    return RefreshIndicator(
      onRefresh: () => _load(force: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 32),
        children: [
          StaggeredEntrance(
            index: i++,
            child: Row(children: [
              kpi('إجمالي المواطنين', s.persons),
              const SizedBox(width: 12),
              kpi('إجمالي العلاقات', s.relations),
            ]),
          ),
          const SizedBox(height: 14),
          StaggeredEntrance(
            index: i++,
            child: PressScale(
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DeceasedPage(controller: c))),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  gradient: V35.headGradient,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: V35.brass),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('قسم المتوفين', style: TextStyle(color: V35.parch, fontSize: 16, fontWeight: FontWeight.w700)),
                          Text('تصفية وتصدير: الكل أو عدد محدد أو المعروض',
                              style: TextStyle(color: V35.brassLight, fontSize: 12.5)),
                        ],
                      ),
                    ),
                    Mono(fmt(dead), size: 20, color: V35.brassLight, weight: FontWeight.w600),
                    const SizedBox(width: 8),
                    const AppIcon(AppIconData.chevron, size: 16, color: V35.brassLight),
                  ],
                ),
              ),
            ),
          ),
          card('التوزيع حسب الجنس', AppIconData.users, s.sex),
          card('الحالة (حي / متوفى)', AppIconData.shield, s.dead, teal: true),
          card('التوزيع حسب المحافظة', AppIconData.home, s.gov, teal: true),
          card('أكبر العائلات', AppIconData.star, s.families),
          card('الفئات العمرية', AppIconData.stats, s.ages),
          card('المواليد حسب العقد', AppIconData.stats, s.decades, teal: true),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => _load(force: true),
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48), foregroundColor: context.v.accentText),
            child: const Text('أعد الحساب'),
          ),
        ],
      ),
    );
  }
}
