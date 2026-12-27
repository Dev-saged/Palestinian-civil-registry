import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../config/brand_config.dart';
import '../../data/export_service.dart';
import '../../data/registry_controller.dart';
import '../../update/update_banner.dart';
import '../icons/app_icons.dart';
import '../motion/motion.dart';
import '../motion/staggered.dart';
import '../common/people.dart';
import '../favorites/favorites_page.dart';
import '../kinship/kinship_page.dart';
import '../quality/quality_page.dart';
import '../search/search_screen.dart';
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
  final _registry = RegistryController();

  @override
  void initState() {
    super.initState();
    _registry.init();
  }

  @override
  void dispose() {
    _registry.dispose();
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
        1 => FavoritesPage(key: const ValueKey('favorites'), controller: _registry),
        2 => KinshipPage(key: const ValueKey('kinship'), controller: _registry),
        3 => StatsPage(key: const ValueKey('stats'), controller: _registry),
        _ => QualityPage(key: const ValueKey('quality'), controller: _registry),
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(BrandConfig.appName, style: Theme.of(context).textTheme.titleMedium),
            Text(
              BrandConfig.tagline,
              style: Theme.of(context)
                  .textTheme
                  .labelSmall
                  ?.copyWith(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7)),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'الإعدادات',
            onPressed: () {
              Haptics.tick(context);
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => SettingsPage(controller: _registry)),
              );
            },
            icon: const AppIcon(AppIconData.settings, semanticLabel: 'الإعدادات'),
          ),
        ],
      ),
      body: Column(
        children: [
          const UpdateBanner(),
          Expanded(
            child: AnimatedSwitcher(
              duration: context.motionEnabled ? MotionSpecs.swap : Duration.zero,
              child: ListenableBuilder(
                key: ValueKey(_index),
                listenable: _registry,
                builder: (context, _) => _page(_index),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) {
          Haptics.tick(context);
          setState(() => _index = i);
        },
        destinations: [
          for (final d in _destinations)
            NavigationDestination(icon: AppIcon(d.icon), label: d.label),
        ],
      ),
    );
  }
}

/// الإعدادات — شاشة مستقلة تُفتح من الترس، لا وجهة في الشريط السفلي.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, this.controller});

  final RegistryController? controller;

  @override
  Widget build(BuildContext context) {
    final b = context.brand;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          StaggeredEntrance(
            index: 0,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: b.card,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: b.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(BrandConfig.appName, style: theme.textTheme.titleLarge?.copyWith(color: b.ink)),
                  const SizedBox(height: 4),
                  Text(BrandConfig.kicker, style: theme.textTheme.bodyMedium?.copyWith(color: b.mute)),
                  const SizedBox(height: 12),
                  Text('تصميم وتطوير ${BrandConfig.author}',
                      style: theme.textTheme.bodySmall?.copyWith(color: b.mute)),
                ],
              ),
            ),
          ),
          if (controller != null)
            ListenableBuilder(
              listenable: controller!,
              builder: (context, _) => _DbSection(c: controller!),
            ),
        ],
      ),
    );
  }
}

/// قسم القاعدة في الإعدادات: الحجم والعدد، استبدالها، حذفها، ومسح سجل البحث.
class _DbSection extends StatelessWidget {
  const _DbSection({required this.c});
  final RegistryController c;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final b = context.brand;
    Widget action(String title, String note, VoidCallback onTap, {bool danger = false}) => ListTile(
          contentPadding: EdgeInsets.zero,
          minTileHeight: 56,
          title: Text(title, style: t.textTheme.bodyLarge?.copyWith(color: danger ? b.danger : null)),
          subtitle: Text(note, style: t.textTheme.bodySmall),
          onTap: onTap,
        );
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('قاعدة السجل', style: t.textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(
            c.hasDatabase
                ? '${fmtNum(c.personCount ?? 0)} شخصاً — ${(c.dbBytes / (1 << 20)).toStringAsFixed(0)} ميجابايت على الهاتف'
                : 'لا قاعدة على الهاتف بعد.',
            style: t.textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          action(c.hasDatabase ? 'استبدال القاعدة' : 'اختيار ملف القاعدة',
              'ملف واحد، أو أجزاء، أو ملف مضغوط', () {
            Navigator.of(context).pop();
            c.pick();
          }),
          FutureBuilder<String>(
            future: ExportService.root(),
            builder: (context, snap) => ListTile(
              contentPadding: EdgeInsets.zero,
              minTileHeight: 56,
              title: Text('مجلد التطبيق', style: t.textTheme.bodyLarge),
              subtitle: Text(
                snap.data == null
                    ? '…'
                    : 'كل ما تصدّره يُحفظ هنا:\n${snap.data!.replaceFirst('/storage/emulated/0/', '')}',
                style: t.textTheme.bodySmall,
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.right,
              ),
            ),
          ),
          action('مسح سجل البحث', 'آخر ما بحثت عنه في شاشة البحث', () {
            c.store.clearLog();
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('مُسح سجل البحث')));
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
    );
  }
}
