
import 'package:app/app.dart';
import 'package:app/config/app_theme.dart';
import 'package:app/update/update_banner.dart';
import 'package:app/update/update_checker.dart';
import 'package:app/update/update_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'shot_helpers.dart';

/// صور كل شاشة في build/screens (فاتح وداكن وخط كبير)، ينشرها CI في فرع screens.
/// شاشة جديدة = سطر في [screens]: الاسم وما يوصل إليها.
final screens = <String, Future<void> Function(WidgetTester)>{
  '01-search': (t) async {},
  '02-favorites': (t) => t.tap(find.text('المفضلة').last),
  '03-kinship': (t) => t.tap(find.text('القرابة').last),
  '04-stats': (t) => t.tap(find.text('الإحصاءات').last),
  '05-quality': (t) => t.tap(find.text('الجودة').last),
  '06-settings': (t) => t.tap(find.byTooltip('الإعدادات')),
};

Future<void> _fonts() => loadFonts();
Future<void> _shoot(WidgetTester t, String n) => shoot(t, n);
Future<void> _open(WidgetTester t, Widget app, {bool dark = false, double text = 1}) =>
    openShot(t, app, dark: dark, text: text);
Future<void> _settle(WidgetTester t) => settle(t);

void main() {
  setUpAll(_fonts);

  for (final MapEntry(key: name, value: go) in screens.entries) {
    for (final (suffix, dark, text) in [('light', false, 1.0), ('dark', true, 1.0), ('large-text', false, 1.6)]) {
      testWidgets('$name $suffix', (tester) async {
        await _open(tester, const App(), dark: dark, text: text);
        await tester.pump(const Duration(seconds: 1));
        await go(tester);
        await _settle(tester);
        await _shoot(tester, '$name-$suffix');
      });
    }
  }

  for (final (suffix, text) in [('light', 1.0), ('large-text', 1.6)]) {
    testWidgets('update states $suffix', (tester) async {
      UpdateManager at(UpdateStage stage) => UpdateManager()
        ..info = const UpdateInfo(version: '1.4.0', code: 9, apkUrl: 'https://example.com/a.apk', notes: '')
        ..progress = 0.42
        ..error = 'انقطع الاتصال، وسيُكمل من حيث توقف'
        ..stage = stage;
      await _open(
        tester,
        MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: AppTheme.build(Brightness.light),
          home: Scaffold(
            body: SafeArea(
              child: SingleChildScrollView(
                child: Column(children: [
                  for (final s in UpdateStage.values.skip(1)) UpdateBanner(manager: at(s)),
                ]),
              ),
            ),
          ),
        ),
        text: text,
      );
      await _settle(tester);
      await _shoot(tester, '90-update-$suffix');
    });
  }

  for (final (name, stage) in [('91-update-sheet', UpdateStage.available), ('92-update-sheet-downloading', UpdateStage.downloading)]) {
    testWidgets(name, (tester) async {
      final m = UpdateManager()
        ..info = const UpdateInfo(
            version: '0.6.1',
            code: 40,
            apkUrl: 'https://example.com/a.apk',
            notes: '# v0.6.1\n\n## الإضافات\n- فحص التحديث من الإعدادات.\n- صفحة تحديث جديدة.\n\n## المميزات\n- شريط تحديث ذهبي.\n\n## الإصلاحات\n- البحث لا ينتظر خلف الإحصائيات.')
        ..progress = 0.63
        ..doneBytes = 7340032
        ..totalBytes = 11650000
        ..stage = stage;
      await _open(
        tester,
        MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          theme: AppTheme.build(Brightness.light),
          home: Scaffold(body: UpdateSheet(manager: m)),
        ),
      );
      await _settle(tester);
      await _shoot(tester, name);
    });
  }

  testWidgets('93-update-settings', (tester) async {
    UpdateManager mk(CheckResult r, {UpdateStage stage = UpdateStage.idle}) => UpdateManager()
      ..lastResult = r
      ..lastChecked = DateTime.now()
      ..info = stage == UpdateStage.idle ? null : const UpdateInfo(version: '0.6.1', code: 40, apkUrl: 'x', notes: '')
      ..stage = stage;
    await _open(
      tester,
      MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: AppTheme.build(Brightness.light),
        home: Scaffold(
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: Column(children: [
                UpdateSettingsCard(manager: mk(CheckResult.upToDate)),
                const SizedBox(height: 12),
                UpdateSettingsCard(manager: mk(CheckResult.available, stage: UpdateStage.available)),
              ]),
            ),
          ),
        ),
      ),
    );
    await _settle(tester);
    await _shoot(tester, '93-update-settings');
  });
}
