import 'dart:io';

import 'package:app/config/app_theme.dart';
import 'package:app/data/prepare_engine.dart';
import 'package:app/data/registry_controller.dart';
import 'package:app/data/registry_repository.dart';
import 'package:app/ui/deceased/deceased_page.dart';
import 'package:app/ui/favorites/favorites_page.dart';
import 'package:app/ui/kinship/kinship_page.dart';
import 'package:app/ui/shell/app_shell.dart';
import 'package:app/ui/person/person_page.dart';
import 'package:app/ui/quality/quality_page.dart';
import 'package:app/ui/search/search_screen.dart';
import 'package:app/ui/stats/stats_page.dart';
import 'package:app/ui/system_bars.dart';
import 'package:app/ui/tree/tree_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqlite3/sqlite3.dart';

import 'prepare_engine_test.dart' show buildRaw, me, uc1, g, u;
import 'shot_helpers.dart';

/// متحكّم يجيب من قاعدة اصطناعية في نفس العزلة، لتُرسم الشاشات ببيانات.
class FakeController extends RegistryController {
  FakeController(this.repo) {
    phase = RegistryPhase.ready;
    personCount = repo.count();
  }
  final RegistryRepository repo;

  @override
  bool get hasDatabase => true;

  @override
  Future<T> run<T>(T Function(RegistryRepository r) fn) async => fn(repo);

  @override
  Future<T> runHeavy<T>(T Function(RegistryRepository r) fn, {String? key}) async => fn(repo);
}

Widget _app(Widget body, bool dark) => MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: AppTheme.build(Brightness.light),
      darkTheme: AppTheme.build(Brightness.dark),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) => SystemBarsFrame(child: child!),
      home: Scaffold(body: body),
    );

void main() {
  late FakeController c;
  setUpAll(() async {
    await loadFonts();
    final dir = Directory.systemTemp.createTempSync('shots');
    final path = '${dir.path}/s.db';
    buildRaw(path);
    final db = sqlite3.open(path);
    PrepareEngine(db).run();
    db.close();
    c = FakeController(RegistryRepository.open(path));
  });

  for (final dark in [false, true]) {
    final sfx = dark ? 'dark' : 'light';

    testWidgets('20-results $sfx', (t) async {
      await openShot(t, _app(SearchScreen(controller: c), dark), dark: dark);
      await t.enterText(find.byType(TextField).first, 'الاحمد');
      await t.testTextInput.receiveAction(TextInputAction.search);
      await settle(t);
      await shoot(t, '20-results-$sfx');
    });

    testWidgets('21-person $sfx', (t) async {
      await openShot(t, _app(PersonPage(controller: c, id: '$me'), dark), dark: dark);
      await settle(t);
      await shoot(t, '21-person-$sfx');
    });
  }

  testWidgets('21-person-compact', (t) async {
    await openShot(t, _app(PersonPage(controller: c, id: '$me'), false));
    await settle(t);
    await t.drag(find.byType(ListView).first, const Offset(0, -500));
    await settle(t);
    await shoot(t, '21-person-compact');
  });

  testWidgets('27-dead-search', (t) async {
    await openShot(t, _app(SearchScreen(controller: c), false));
    await t.enterText(find.byType(TextField).first, 'الاحمد');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await settle(t);
    await t.tap(find.text('بحث متقدّم'));
    await settle(t);
    final status = find.byType(DropdownButtonFormField<String>).at(1);
    await t.ensureVisible(status);
    await settle(t);
    await t.tap(status);
    await settle(t);
    await t.tap(find.text('متوفى').last);
    await settle(t);
    await t.ensureVisible(find.text('ابحث بالحقول'));
    await t.tap(find.text('ابحث بالحقول'));
    await settle(t);
    await t.scrollUntilVisible(find.text('النتائج:'), 300, scrollable: find.byType(Scrollable).first);
    await settle(t);
    await shoot(t, '27-dead-search');
  });

  testWidgets('22-stats', (t) async {
    await openShot(t, _app(StatsPage(controller: c), false));
    await settle(t);
    await shoot(t, '22-stats');
  });

  testWidgets('23-quality', (t) async {
    await openShot(t, _app(QualityPage(controller: c), false));
    await settle(t);
    await shoot(t, '23-quality');
  });

  testWidgets('24-tree', (t) async {
    await openShot(t, _app(TreePage(controller: c, id: '$me'), false));
    await settle(t);
    await shoot(t, '24-tree');
  });

  testWidgets('24c-tree-list', (t) async {
    await openShot(t, _app(TreePage(controller: c, id: '$me'), false));
    await settle(t);
    await t.tap(find.text('قائمة'));
    await settle(t);
    await shoot(t, '24c-tree-list');
  });

  testWidgets('28-favorites', (t) async {
    c.store.setFavorite('$me', 'عبد الله أحمد سالم الأحمد', true);
    c.store.setFavorite('$g', 'إبراهيم سالم سالم الأحمد', true);
    c.store.setFavorite('$u', 'يوسف إبراهيم سالم الأحمد', true);
    await openShot(t, _app(FavoritesPage(controller: c), false));
    await settle(t);
    await shoot(t, '28-favorites');
  });

  testWidgets('29-deceased', (t) async {
    await openShot(t, _app(DeceasedPage(controller: c), false));
    await settle(t);
    await shoot(t, '29-deceased');
  });

  testWidgets('30-settings-data', (t) async {
    await openShot(t, _app(SettingsPage(controller: c), false));
    await settle(t);
    await shoot(t, '30-settings-data');
  });

  testWidgets('25-kinship', (t) async {
    await openShot(t, _app(KinshipPage(controller: c, initialA: '$me'), false));
    await settle(t);
    await t.enterText(find.byType(TextField).first, '$uc1');
    await t.tap(find.text('بحث'));
    await settle(t);
    await t.tap(find.text('$uc1').last);
    await settle(t);
    await shoot(t, '25-kinship');
  });

  testWidgets('26-advanced', (t) async {
    await openShot(t, _app(SearchScreen(controller: c), false));
    await t.tap(find.text('بحث متقدّم'));
    await settle(t);
    await shoot(t, '26-advanced');
  });
}
