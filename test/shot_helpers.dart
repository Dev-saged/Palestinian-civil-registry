import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// يحمّل كل عائلة خط باسمها من FontManifest (العربي والأرقام كلٌّ على حدة)، وخط النظام للاحتياط.
Future<void> loadFonts() async {
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final fam in manifest.cast<Map<String, Object?>>()) {
    final name = fam['family'] as String;
    if (name.startsWith('packages/') || name.contains('MaterialIcons')) continue;
    final loader = FontLoader(name);
    for (final f in (fam['fonts'] as List).cast<Map<String, Object?>>()) {
      loader.addFont(rootBundle.load(f['asset'] as String));
    }
    await loader.load();
  }
  final system = FontLoader('Roboto');
  for (final f in Directory('test/fonts').listSync().whereType<File>().where((f) => f.path.endsWith('.ttf'))) {
    system.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
  }
  await system.load();
}

Future<void> shoot(WidgetTester tester, String name) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('build/screens/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> openShot(WidgetTester tester, Widget app, {bool dark = false, double text = 1}) async {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2;
  // شريط حالة 24dp وأزرار تنقل 48dp كهاتف حقيقي: اللقطات تُثبت أن لا شيء تحتهما.
  tester.view.padding = const FakeViewPadding(top: 48, bottom: 96);
  tester.platformDispatcher.platformBrightnessTestValue = dark ? Brightness.dark : Brightness.light;
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  await tester.pumpWidget(RepaintBoundary(key: const ValueKey('shot'), child: app));
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 25; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
