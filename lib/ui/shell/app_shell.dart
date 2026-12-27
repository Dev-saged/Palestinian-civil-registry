import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../config/brand_config.dart';
import '../../data/export_service.dart';
import '../../data/queries.dart';
import '../../data/registry_controller.dart';
import '../../update/update_banner.dart';
import '../../update/update_manager.dart';
import '../icons/app_icons.dart';
import '../motion/motion.dart';
import '../motion/staggered.dart';
import '../favorites/favorites_page.dart';
import '../kinship/kinship_page.dart';
import '../quality/quality_page.dart';
import '../../app.dart';
import '../motion/press_scale.dart';
import '../search/search_screen.dart';
import '../v35/kit.dart';
import '../stats/stats_page.dart';

/// هيكل التنقل: نفس الوجهات الخمس في الواجهة الحالية v3.5 — بحث · المفضلة ·
/// القرابة · الإحصاءات · الجودة — والإعدادات ترس أعلى الشاشة لا وجهة سادسة
/// (قرار ساجد الموثّق: شريط من خمسة، والترس في الأعلى).
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _Destination {
  const _Destination(this.label, this.icon);
  final String label;
  final AppIconData icon;
}

class _AppShellState extends State<AppShell> {
  int _index = 0;
  final _visited = <int>{0};
  final _registry = RegistryController();
  // مدير تحديث واحد للشريط والإعدادات: الفحص عند الفتح، ويدوياً من الإعدادات.
  final _update = UpdateManager();

  @override
  void initState() {
    super.initState();
    _registry.init();
    _update.start();
  }

  @override
  void dispose() {
    _registry.dispose();
    _update.dispose();
    super.dispose();
  }

  static const _destinations = <_Destination>[
    _Destination('بحث', AppIconData.search),
    _Destination('المفضلة', AppIconData.star),
    _Destination('القرابة', AppIconData.kinship),
    _Destination('الإحصاءات', AppIconData.stats),
    _Destination('الجودة', AppIconData.shield),
  ];

  Widget _page(int i) => switch (i) {
        0 => SearchScreen(key: const ValueKey('search'), controller: _registry),
        1 => FavoritesPage(key: const ValueKey('favorites'), controller: _registry, active: _index == 1),
        2 => KinshipPage(key: const ValueKey('kinship'), controller: _registry),
        3 => StatsPage(key: const ValueKey('stats'), controller: _registry),
        _ => QualityPage(key: const ValueKey('quality'), controller: _registry),
      };

  void _settings() {
    Haptics.tick(context);
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SettingsPage(controller: _registry, update: _update)));
  }

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    return Scaffold(
      backgroundColor: v.paper,
      body: Column(
        children: [
          if (_index == 0) Masthead(onSettings: _settings),
          UpdateBanner(manager: _update),
          // التبويبات التي فُتحت تبقى حيّة: نتائج البحث وحالة كل صفحة لا تضيع عند التنقل.
          Expanded(
            child: IndexedStack(
              index: _index,
              children: [
                for (var i = 0; i < _destinations.length; i++)
                  _visited.contains(i)
                      ? TickerMode(
                          enabled: i == _index,
                          child: ListenableBuilder(listenable: _registry, builder: (context, _) => _page(i)),
                        )
                      : const SizedBox.shrink(),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: _BottomNav(
        index: _index,
        items: _destinations,
        onTap: (i) {
          Haptics.tick(context);
          setState(() {
            _index = i;
            _visited.add(i);
          });
        },
      ),
    );
  }
}

/// الشريط السفلي كما في v3.5 (`.bnav`): أبيض، والوجهة الحالية زيتية مرفوعة قليلاً
/// وفوقها خط نحاسي قصير.
class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.index, required this.items, required this.onTap});
  final int index;
  final List<_Destination> items;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.only(bottom: bottom),
      decoration: BoxDecoration(
        color: v.card,
        border: Border(top: BorderSide(color: v.line)),
        boxShadow: [BoxShadow(color: V35.teal900.withValues(alpha: 0.06), blurRadius: 16, offset: const Offset(0, -4))],
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: Semantics(
                selected: i == index,
                button: true,
                label: items[i].label,
                child: InkWell(
                  onTap: () => onTap(i),
                  child: SizedBox(
                    height: 64,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (i == index)
                          Positioned(
                            top: 0,
                            child: Container(
                              width: 30,
                              height: 3,
                              decoration: const BoxDecoration(
                                color: V35.brass,
                                borderRadius: BorderRadius.vertical(bottom: Radius.circular(4)),
                              ),
                            ),
                          ),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedSlide(
                              offset: i == index ? const Offset(0, -0.08) : Offset.zero,
                              duration: context.motionEnabled ? MotionSpecs.press : Duration.zero,
                              child: AppIcon(items[i].icon, size: 23, color: i == index ? context.v.accentText : v.muted),
                            ),
                            const SizedBox(height: 3),
                            Text(items[i].label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: i == index ? context.v.accentText : v.muted,
                                )),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// الإعدادات كما في v3.5: سمة الواجهة، قاعدة البيانات بأرقامها، حالة النظام،
/// مجلد التطبيق، وإجراءات القاعدة.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, this.controller, this.update});

  final RegistryController? controller;
  final UpdateManager? update;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    final c = controller;
    return Scaffold(
      backgroundColor: v.paper,
      body: Column(
        children: [
          SectionHead(title: 'الإعدادات', onClose: () => Navigator.of(context).maybePop()),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 32),
              children: [
                StaggeredEntrance(
                  index: 0,
                  child: V35Card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const CardTitle('سمة الواجهة', icon: AppIconData.settings),
                        const SizedBox(height: 12),
                        ValueListenableBuilder<ThemeMode>(
                          valueListenable: themeMode,
                          builder: (context, mode, _) => _Seg(
                            value: mode,
                            onChanged: (m) {
                              themeMode.value = m;
                              c?.store.setSetting('theme', m.name);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (c != null)
                  ListenableBuilder(listenable: c, builder: (context, _) => _DbSection(c: c)),
                if (update != null) ...[
                  const SizedBox(height: 14),
                  UpdateSettingsCard(manager: update!),
                ],
                const SizedBox(height: 14),
                V35Card(
                  child: Column(
                    children: [
                      const Seal(size: 64),
                      const SizedBox(height: 10),
                      Text(BrandConfig.appName,
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: v.textStrong)),
                      Text(BrandConfig.kicker, style: TextStyle(fontSize: 13, color: v.muted)),
                      const SizedBox(height: 8),
                      Text('تصميم وتطوير ${BrandConfig.author}',
                          style: const TextStyle(fontSize: 13, color: V35.brassDeep, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Seg extends StatelessWidget {
  const _Seg({required this.value, required this.onChanged});
  final ThemeMode value;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: v.paper2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: v.lineStrong),
      ),
      child: Row(
        children: [
          for (final (m, t) in [(ThemeMode.system, 'تلقائي'), (ThemeMode.light, 'فاتح'), (ThemeMode.dark, 'داكن')])
            Expanded(
              child: PressScale(
                onTap: () => onChanged(m),
                child: AnimatedContainer(
                  duration: context.motionEnabled ? MotionSpecs.press : Duration.zero,
                  constraints: const BoxConstraints(minHeight: 44),
                  decoration: BoxDecoration(
                    color: value == m ? V35.teal800 : null,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  alignment: Alignment.center,
                  child: Text(t,
                      style: TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w600, color: value == m ? Colors.white : v.ink)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// قاعدة البيانات: الأعداد والحجم، حالة النظام، المجلد، والإجراءات.
class _DbSection extends StatelessWidget {
  const _DbSection({required this.c});
  final RegistryController c;

  static String _size(int b) => b >= 1 << 30
      ? '${(b / (1 << 30)).toStringAsFixed(2)} GB'
      : '${(b / (1 << 20)).toStringAsFixed(b < 10 << 20 ? 1 : 0)} MB';

  /// الأعداد الفعلية من القاعدة (العلاقات، الأكواد، مكوّنات التجهيز)، محفوظة ببصمة القاعدة.
  static Future<Map<String, Object?>> _health(RegistryController c) async {
    final hit = c.store.cached('cache:health', c.fingerprint);
    if (hit is Map) return hit.cast<String, Object?>();
    final h = await c.runHeavy(Q.health, key: 'health');
    c.store.putCache('cache:health', c.fingerprint, h);
    return h;
  }

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    Widget tile(String label, String value) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
            decoration: BoxDecoration(
              color: v.paper2,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: v.line),
            ),
            child: Column(
              children: [
                Mono(value, size: 18, color: v.accentText, weight: FontWeight.w600),
                const SizedBox(height: 2),
                Text(label, style: TextStyle(fontSize: 12, color: v.muted)),
              ],
            ),
          ),
        );
    Widget line(String k, Widget val) => Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: v.line))),
          child: Row(
            children: [
              Expanded(child: Text(k, style: TextStyle(fontSize: 13.5, color: v.muted))),
              val,
            ],
          ),
        );
    Widget badge(bool ok, String yes, String no) => Pill(ok ? yes : no, color: ok ? context.v.accentText : V35.brassDeep);
    Widget action(String title, String note, VoidCallback onTap, {bool danger = false}) => InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: danger ? V35.danger : v.ink)),
                      Text(note, style: TextStyle(fontSize: 12.5, color: v.muted)),
                    ],
                  ),
                ),
                AppIcon(AppIconData.chevron, size: 16, color: v.muted),
              ],
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: V35Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CardTitle('قاعدة البيانات', icon: AppIconData.list),
            const SizedBox(height: 12),
            if (c.hasDatabase) ...[
              FutureBuilder<Map<String, Object?>>(
                future: _health(c),
                builder: (context, snap) {
                  final h = snap.data;
                  String n(String k) => h == null ? '…' : fmt(h[k] as int? ?? 0);
                  Widget state(String k, String yes, String no) =>
                      h == null ? Text('…', style: TextStyle(color: v.muted)) : badge(h[k] == true, yes, no);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(children: [
                        tile('المواطنون', fmt(c.personCount ?? 0)),
                        const SizedBox(width: 8),
                        tile('العلاقات', n('relations')),
                        const SizedBox(width: 8),
                        tile('الأكواد', n('codes')),
                      ]),
                      const SizedBox(height: 8),
                      line('حجم القاعدة', Mono(_size(c.dbBytes), size: 13.5, color: v.ink, weight: FontWeight.w600)),
                      line('محرك البيانات',
                          Text('SQLite — قراءة مباشرة من الهاتف', style: TextStyle(fontSize: 13, color: v.ink))),
                      const SizedBox(height: 10),
                      Row(children: [
                        AppIcon(AppIconData.shield, size: 16, color: v.accentText),
                        const SizedBox(width: 6),
                        Text('حالة النظام',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: v.textStrong)),
                      ]),
                      line('الأسماء المطبّعة', state('normalized', 'جاهزة', 'غير متوفرة')),
                      line('فهرس البحث الجزئي FTS5', state('fts', 'جاهز', 'غير متوفر')),
                      line('القرابة الممتدة', state('extended', 'جاهزة', 'غير متوفرة')),
                    ],
                  );
                },
              ),
            ] else
              Text('لا قاعدة على الهاتف بعد.', style: TextStyle(fontSize: 13.5, color: v.muted)),
            const SizedBox(height: 6),
            FutureBuilder<String>(
              future: ExportService.root(),
              builder: (context, snap) => line(
                'مجلد التطبيق',
                Flexible(
                  child: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      (snap.data ?? '…').replaceFirst('/storage/emulated/0/', ''),
                      textAlign: TextAlign.left,
                      style: mono(11.5, v.ink),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            action(c.hasDatabase ? 'استبدال القاعدة' : 'اختيار ملف القاعدة', 'ملف واحد، أو أجزاء، أو ملف مضغوط', () {
              Navigator.of(context).pop();
              c.pick();
            }),
            action('مسح سجل البحث', 'آخر ما بحثت عنه في شاشة البحث', () {
              c.store.clearLog();
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('مُسح سجل البحث')));
            }),
            action('مسح الإحصاءات والجودة المحفوظة', 'تُحسب من جديد عند فتحها', () {
              c.store.clearCache();
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('مُسح الحساب المحفوظ')));
            }),
            if (c.hasDatabase)
              action('حذف القاعدة من الهاتف', 'يحرّر المساحة. المفضلة والملاحظات تبقى.', () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('حذف القاعدة؟'),
                    content: const Text('ستحتاج لاختيار الملف وتجهيزه من جديد لتعود للبحث.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
                      FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('احذف')),
                    ],
                  ),
                );
                if (ok == true) await c.deleteDatabase();
              }, danger: true),
          ],
        ),
      ),
    );
  }
}
