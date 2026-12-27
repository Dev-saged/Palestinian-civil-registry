import 'package:app/app.dart';
import 'package:app/config/app_theme.dart';
import 'package:app/schema/module_schema.dart';
import 'package:app/ui/engine/generic_list.dart';
import 'package:app/ui/icons/app_icons.dart';
import 'package:app/ui/shell/app_shell.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Empty implements ModuleRepository {
  @override
  Future<List<RowData>> load(ModuleSchema schema) async => const [];
}

void main() {
  testWidgets('app builds RTL and opens on search', (tester) async {
    await tester.pumpWidget(const App());
    await tester.pump(const Duration(seconds: 1));
    final dir = Directionality.of(tester.element(find.byType(AppShell)));
    expect(dir, TextDirection.rtl);
    expect(find.text('اسم كامل أو جزء منه، أو رقم هوية'), findsOneWidget);
  });

  testWidgets('the five destinations of v3.5 are present', (tester) async {
    await tester.pumpWidget(const App());
    await tester.pump(const Duration(seconds: 1));
    for (final label in ['بحث', 'المفضلة', 'القرابة', 'الإحصاءات', 'الجودة']) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    expect(find.text('الإعدادات'), findsNothing);
  });

  testWidgets('each destination shows its designed empty state', (tester) async {
    await tester.pumpWidget(const App());
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('المفضلة').last);
    await tester.pumpAndSettle();
    expect(find.text('لا مفضلة بعد'), findsOneWidget);
    await tester.tap(find.text('الجودة').last);
    await tester.pumpAndSettle();
    expect(find.text('جودة البيانات'), findsOneWidget);
  });

  testWidgets('settings opens from the gear, not from the bottom bar', (tester) async {
    await tester.pumpWidget(const App());
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byTooltip('الإعدادات'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsPage), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('تصميم وتطوير'), 300,
        scrollable: find.descendant(of: find.byType(SettingsPage), matching: find.byType(Scrollable)).first);
    expect(find.textContaining('تصميم وتطوير'), findsOneWidget);
  });

  testWidgets('empty repository shows designed empty state', (tester) async {
    await tester.pumpWidget(MaterialApp(
      locale: const Locale('ar'),
      theme: AppTheme.build(Brightness.light),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: GenericList(schema: itemsSchema, repository: _Empty()),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(itemsSchema.emptyHint), findsOneWidget);
  });

  testWidgets('with animations disabled content appears without delay', (tester) async {
    await tester.pumpWidget(const MediaQuery(
      data: MediaQueryData(disableAnimations: true),
      child: App(),
    ));
    await tester.pump();
    expect(find.text('اختر ملف قاعدة السجل'), findsOneWidget);
  });

  testWidgets('directional icons mirror in RTL only', (tester) async {
    Future<bool> mirrored(TextDirection d) async {
      await tester.pumpWidget(Directionality(textDirection: d, child: const AppIcon(AppIconData.back)));
      return find.byType(Transform).evaluate().any((e) {
        final t = e.widget as Transform;
        return t.transform.storage[0] < 0;
      });
    }

    expect(await mirrored(TextDirection.rtl), isTrue);
    expect(await mirrored(TextDirection.ltr), isFalse);
  });
}
