import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../config/brand_config.dart';
import 'registry_repository.dart';

/// التصدير: بطاقة العائلة PDF (الشخص + الزوج/ة + الأبناء + الوالدان)، وجداول CSV
/// تفتح في إكسل مباشرة (UTF-8 مع BOM فتظهر العربية سليمة).
class ExportService {
  const ExportService._();

  static const folderName = 'السجل المدني';
  static String? _root;

  /// مجلد التطبيق على الهاتف: «المستندات/السجل المدني» يراه أي مدير ملفات. إن منع
  /// النظام الكتابة فيه (أندرويد 10 وما قبله بلا إذن) يُستعمل مجلد التطبيق الخاص.
  static Future<String> root() async {
    if (_root != null) return _root!;
    final candidates = <String>[
      '/storage/emulated/0/Documents/$folderName',
      if (await _safe(getExternalStorageDirectory) case final d?) '${d.path}/$folderName',
      '${(await getApplicationDocumentsDirectory()).path}/$folderName',
    ];
    for (final c in candidates) {
      try {
        final d = Directory(c);
        await d.create(recursive: true);
        final probe = File('$c/.probe');
        await probe.writeAsString('ok');
        await probe.delete();
        return _root = c;
      } catch (_) {}
    }
    return _root = (await getTemporaryDirectory()).path;
  }

  static Future<Directory?> _safe(Future<Directory?> Function() f) async {
    try {
      return await f();
    } catch (_) {
      return null;
    }
  }

  /// الأقسام داخل المجلد.
  static const cards = 'بطاقات العائلة', tables = 'جداول', deceased = 'المتوفون', trees = 'أشجار العائلات';

  static Future<Directory> _dir([String sub = tables]) async {
    final d = Directory('${await root()}/$sub');
    await d.create(recursive: true);
    return d;
  }

  static String stamp() {
    final n = DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${n.year}${two(n.month)}${two(n.day)}-${two(n.hour)}${two(n.minute)}';
  }

  static Future<String> tempPath(String name, [String sub = tables]) async =>
      '${(await _dir(sub)).path}/$name';

  /// يحفظ صورة الشجرة PNG، أو PDF بصفحة على قدّ الصورة.
  static Future<String> treeFile(Uint8List png, int w, int h, String name, {required bool pdf}) async {
    final base = '$name-${stamp()}';
    if (!pdf) {
      final path = await tempPath('$base.png', trees);
      await File(path).writeAsBytes(png, flush: true);
      return path;
    }
    final doc = pw.Document(title: name, author: BrandConfig.appName);
    final img = pw.MemoryImage(png);
    // صفحة بنسبة الصورة، عرضها 842 نقطة (A4 أفقي) أو أكثر للأشجار العريضة.
    final pw0 = w >= h ? 842.0 : 595.0;
    final ph0 = pw0 * h / w;
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat(pw0, ph0, marginAll: 0),
      build: (_) => pw.Image(img, fit: pw.BoxFit.contain),
    ));
    final path = await tempPath('$base.pdf', trees);
    await File(path).writeAsBytes(await doc.save(), flush: true);
    return path;
  }

  static Future<void> share(String path, {String? text}) =>
      SharePlus.instance.share(ShareParams(files: [XFile(path)], text: text));

  static Future<void> shareText(String text) => SharePlus.instance.share(ShareParams(text: text));

  /// جدول أشخاص إلى CSV.
  static Future<String> peopleCsv(List<Person> people, String name, [String sub = tables]) async {
    final b = StringBuffer('\uFEFF${RegistryRepository.csvHeader.join(',')}\r\n');
    for (final p in people) {
      b.write('${RegistryRepository.csvRow(p)}\r\n');
    }
    final path = await tempPath('$name-${stamp()}.csv', sub);
    await File(path).writeAsString(b.toString());
    return path;
  }

  /// بطاقة العائلة بصيغة A4.
  static Future<String> familyCard(PersonDetail d) async {
    final reg = pw.Font.ttf(await rootBundle.load('assets/fonts/IBMPlexSansArabic-Regular.ttf'));
    final bold = pw.Font.ttf(await rootBundle.load('assets/fonts/IBMPlexSansArabic-Bold.ttf'));
    PdfColor c(BrandTone t) => PdfColor.fromInt(t.light.toColor().toARGB32());
    final teal = c(BrandConfig.primary);
    final brass = c(BrandConfig.accent);
    final paper = c(BrandConfig.surfaceAlt);
    final mute = c(BrandConfig.mute);
    final p = d.person;
    final ref = 'م-${p.id}-${stamp()}';
    final now = DateTime.now();
    final issued = '${now.day}/${now.month}/${now.year}';

    pw.Widget field(String k, String v) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 3),
          child: pw.Row(children: [
            pw.SizedBox(width: 95, child: pw.Text(k, style: pw.TextStyle(color: mute, fontSize: 10))),
            pw.Expanded(child: pw.Text(v.isEmpty ? '—' : v, style: pw.TextStyle(font: bold, fontSize: 11))),
          ]),
        );

    pw.Widget table(String title, List<Relative> rows) {
      if (rows.isEmpty) return pw.SizedBox();
      const head = ['الصلة', 'الاسم', 'رقم الهوية', 'الميلاد', 'العمر', 'الوفاة'];
      return pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.SizedBox(height: 14),
        pw.Text(title, style: pw.TextStyle(font: bold, fontSize: 12, color: teal)),
        pw.SizedBox(height: 6),
        pw.TableHelper.fromTextArray(
          headers: head,
          data: [
            for (final r in rows)
              [r.label, r.person.fullName, r.person.id, r.person.birth,
                r.person.age?.toString() ?? '', r.person.death]
          ],
          headerStyle: pw.TextStyle(font: bold, fontSize: 9, color: PdfColors.white),
          headerDecoration: pw.BoxDecoration(color: teal),
          cellStyle: const pw.TextStyle(fontSize: 9),
          cellAlignment: pw.Alignment.centerRight,
          headerAlignment: pw.Alignment.centerRight,
          oddRowDecoration: pw.BoxDecoration(color: paper),
          border: null,
          columnWidths: {
            0: const pw.FixedColumnWidth(48),
            1: const pw.FlexColumnWidth(3),
            2: const pw.FixedColumnWidth(62),
            3: const pw.FixedColumnWidth(58),
            4: const pw.FixedColumnWidth(30),
            5: const pw.FixedColumnWidth(58),
          },
        ),
      ]);
    }

    final doc = pw.Document(theme: pw.ThemeData.withFont(base: reg, bold: bold));
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      textDirection: pw.TextDirection.rtl,
      margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 32),
      header: (_) => pw.Column(children: [
        pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(BrandConfig.kicker, style: pw.TextStyle(color: mute, fontSize: 9)),
            pw.Text('بطاقة عائلة', style: pw.TextStyle(font: bold, fontSize: 20, color: teal)),
          ]),
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.end, children: [
            pw.Text('المرجع: $ref', style: const pw.TextStyle(fontSize: 9)),
            pw.Text('تاريخ الإصدار: $issued', style: const pw.TextStyle(fontSize: 9)),
          ]),
        ]),
        pw.SizedBox(height: 8),
        pw.Container(height: 2, color: brass),
        pw.SizedBox(height: 12),
      ]),
      footer: (c) => pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceBetween, children: [
        pw.Text('${BrandConfig.appName} — ${BrandConfig.author}', style: pw.TextStyle(color: mute, fontSize: 8)),
        pw.Text('${c.pageNumber} / ${c.pagesCount}', style: pw.TextStyle(color: mute, fontSize: 8)),
      ]),
      build: (_) => [
        pw.Container(
          padding: const pw.EdgeInsets.all(14),
          decoration: pw.BoxDecoration(color: paper, borderRadius: pw.BorderRadius.circular(8)),
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(p.fullName, style: pw.TextStyle(font: bold, fontSize: 16)),
            pw.SizedBox(height: 8),
            field('رقم الهوية', p.id),
            field('اسم الأم', p.mother),
            field('الجنس', p.sex),
            field('تاريخ الميلاد', p.birth),
            field('العمر', p.age == null ? '' : '${p.age} سنة'),
            if (p.deceased) field('تاريخ الوفاة', p.death),
            field('المحافظة', p.region),
            field('المدينة', p.city),
          ]),
        ),
        table('الزوج / الزوجة', d.of(RelGroup.spouses)),
        table('الأبناء', d.of(RelGroup.children)),
        table('الوالدان', d.of(RelGroup.parents)),
      ],
    ));
    final path = await tempPath('بطاقة-عائلة-${p.id}-${stamp()}.pdf', cards);
    await File(path).writeAsBytes(await doc.save());
    return path;
  }

  /// نص مختصر للنسخ أو المشاركة.
  static String summary(PersonDetail d) {
    final p = d.person;
    final b = StringBuffer()
      ..writeln(p.fullName)
      ..writeln('رقم الهوية: ${p.id}');
    if (p.mother.isNotEmpty) b.writeln('الأم: ${p.mother}');
    if (p.birth.isNotEmpty) b.writeln('الميلاد: ${p.birth}${p.age != null ? ' (${p.age} سنة)' : ''}');
    if (p.deceased) b.writeln('الوفاة: ${p.death}');
    if (p.place.isNotEmpty) b.writeln('المكان: ${p.place}');
    for (final g in [RelGroup.spouses, RelGroup.children]) {
      final rows = d.of(g);
      if (rows.isEmpty) continue;
      b.writeln('${g.label}:');
      for (final r in rows) {
        b.writeln('• ${r.person.fullName} — ${r.person.id}');
      }
    }
    return b.toString().trim();
  }
}
