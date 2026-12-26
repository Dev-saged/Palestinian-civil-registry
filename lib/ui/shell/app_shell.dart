import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../config/brand_config.dart';
import '../../update/update_banner.dart';
import '../icons/app_icons.dart';
import '../motion/motion.dart';
import '../motion/staggered.dart';

/// هيكل التنقل: نفس الوجهات الخمس في الواجهة الحالية v3.5 — بحث · المفضلة ·
/// القرابة · الإحصاءات · الجودة — والإعدادات ترس أعلى الشاشة لا وجهة سادسة
/// (قرار ساجد الموثّق: شريط من خمسة، والترس في الأعلى).
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _Destination {
  const _Destination(this.label, this.icon, this.page);
  final String label;
  final AppIconData icon;
  final Widget page;
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  static const _destinations = <_Destination>[
    _Destination('بحث', AppIconData.search, _SearchPage(key: ValueKey('search'))),
    _Destination('المفضلة', AppIconData.star, _FavoritesPage(key: ValueKey('favorites'))),
    _Destination('القرابة', AppIconData.kinship, _KinshipPage(key: ValueKey('kinship'))),
    _Destination('الإحصاءات', AppIconData.stats, _StatsPage(key: ValueKey('stats'))),
    _Destination('الجودة', AppIconData.shield, _QualityPage(key: ValueKey('quality'))),
  ];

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
                MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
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
              child: _destinations[_index].page,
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

/// حالة فارغة مصمَّمة: عنوان وسطر يشرح ما سيظهر هنا، بلا دوّارات.
class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.icon, required this.title, required this.hint});

  final AppIconData icon;
  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final b = context.brand;
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            StaggeredEntrance(
              index: 0,
              child: AppIcon(icon, size: 40, color: b.mute),
            ),
            const SizedBox(height: 16),
            StaggeredEntrance(
              index: 1,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(color: b.ink, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 8),
            StaggeredEntrance(
              index: 2,
              child: Text(
                hint,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: b.mute, height: 1.6),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchPage extends StatelessWidget {
  const _SearchPage({super.key});

  @override
  Widget build(BuildContext context) {
    final b = context.brand;
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        StaggeredEntrance(
          index: 0,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: b.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: b.line),
            ),
            child: Row(
              children: [
                AppIcon(AppIconData.search, size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'اسم كامل أو جزء منه، أو رقم هوية',
                    style: theme.textTheme.bodyLarge?.copyWith(color: b.mute),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 28),
        const _Placeholder(
          icon: AppIconData.search,
          title: 'لا قاعدة بيانات بعد',
          hint: 'اختر ملف قاعدة السجل من الإعدادات لتبدأ البحث. التطبيق يعمل بلا إنترنت.',
        ),
      ],
    );
  }
}

class _FavoritesPage extends StatelessWidget {
  const _FavoritesPage({super.key});

  @override
  Widget build(BuildContext context) => const _Placeholder(
        icon: AppIconData.star,
        title: 'لا مفضلة بعد',
        hint: 'اسحب أي بطاقة شخص جانباً لإضافتها هنا.',
      );
}

class _KinshipPage extends StatelessWidget {
  const _KinshipPage({super.key});

  @override
  Widget build(BuildContext context) => const _Placeholder(
        icon: AppIconData.kinship,
        title: 'حاسبة القرابة',
        hint: 'اختر شخصين ليظهر نوع الصلة بينهما ومسارها عبر أقرب سلف مشترك.',
      );
}

class _StatsPage extends StatelessWidget {
  const _StatsPage({super.key});

  @override
  Widget build(BuildContext context) => const _Placeholder(
        icon: AppIconData.stats,
        title: 'الإحصاءات',
        hint: 'التوزيع حسب الجنس والمحافظة والأعمار، وأكبر العائلات.',
      );
}

class _QualityPage extends StatelessWidget {
  const _QualityPage({super.key});

  @override
  Widget build(BuildContext context) => const _Placeholder(
        icon: AppIconData.shield,
        title: 'جودة البيانات',
        hint: 'العلاقات اليتيمة والحقول الناقصة والمعرّفات المكررة، كل حالة بسجلاتها.',
      );
}

/// الإعدادات — شاشة مستقلة تُفتح من الترس، لا وجهة في الشريط السفلي.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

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
        ],
      ),
    );
  }
}
