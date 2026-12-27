import 'dart:async';
import 'dart:io';

/// يجمع ملف القاعدة من ما يختاره المستخدم: ملف واحد، أو ملف مضغوط .gz،
/// أو أجزاء مقسّمة (citizenDB.part01 … part11) تُرتَّب بترتيب طبيعي وتُوصل.
/// القراءة والكتابة تدفّق بأجزاء صغيرة، فلا يُحمَّل الملف في الذاكرة مهما كبر.
class DbAssembler {
  DbAssembler._();

  static const List<int> sqliteHeader = [
    0x53, 0x51, 0x4C, 0x69, 0x74, 0x65, 0x20, 0x66, // SQLite f
    0x6F, 0x72, 0x6D, 0x61, 0x74, 0x20, 0x33, 0x00, // ormat 3\0
  ];

  /// ترتيب طبيعي بالاسم: part2 قبل part10.
  static List<String> orderParts(List<String> paths) {
    final out = [...paths];
    out.sort((a, b) => naturalCompare(_name(a), _name(b)));
    return out;
  }

  static int naturalCompare(String a, String b) {
    final re = RegExp(r'(\d+)|(\D+)');
    final ta = re.allMatches(a.toLowerCase()).map((m) => m.group(0)!).toList();
    final tb = re.allMatches(b.toLowerCase()).map((m) => m.group(0)!).toList();
    for (var i = 0; i < ta.length && i < tb.length; i++) {
      final na = int.tryParse(ta[i]);
      final nb = int.tryParse(tb[i]);
      final c = (na != null && nb != null) ? na.compareTo(nb) : ta[i].compareTo(tb[i]);
      if (c != 0) return c;
    }
    return ta.length.compareTo(tb.length);
  }

  static String _name(String p) => p.split(Platform.pathSeparator).last;

  /// يكتب الناتج في [outPath] عبر ملف `.part` ثم إعادة تسمية ذرّية،
  /// فلا يبقى ملف نصف مكتوب باسم القاعدة إن انقطع العمل.
  /// [deleteInputs]: يحذف كل جزء بعد نسخه (نسخ الملتقط المؤقتة) لتوفير المساحة.
  static Future<void> assemble(
    List<String> inputs,
    String outPath, {
    void Function(int done, int total)? onProgress,
    bool deleteInputs = false,
  }) async {
    if (inputs.isEmpty) throw const AssemblyError('لم يُختر أي ملف.');
    final ordered = orderParts(inputs);
    final files = [for (final p in ordered) File(p)];
    var total = 0;
    for (final f in files) {
      if (!await f.exists()) throw AssemblyError('الملف غير موجود: ${_name(f.path)}');
      total += await f.length();
    }

    final gz = await _startsWith(files.first, const [0x1F, 0x8B]);
    final tmp = File('$outPath.part');
    if (await tmp.exists()) await tmp.delete();
    await tmp.parent.create(recursive: true);

    var done = 0;
    var lastReport = 0;
    Stream<List<int>> joined() async* {
      for (final f in files) {
        await for (final chunk in f.openRead()) {
          done += chunk.length;
          if (onProgress != null && done - lastReport >= 4 << 20) {
            lastReport = done;
            onProgress(done, total);
          }
          yield chunk;
        }
        if (deleteInputs) await f.delete();
      }
    }

    final source = gz ? joined().transform(gzip.decoder) : joined();
    final sink = tmp.openWrite();
    try {
      await sink.addStream(source);
      await sink.flush();
    } on FormatException {
      await sink.close();
      await tmp.delete();
      throw const AssemblyError('الملف المضغوط تالف أو ناقص. تأكّد من اكتمال التنزيل ومن اختيار كل الأجزاء.');
    } finally {
      await sink.close();
    }
    onProgress?.call(total, total);

    if (!await _startsWith(tmp, sqliteHeader)) {
      await tmp.delete();
      throw const AssemblyError('الملف الناتج ليس قاعدة SQLite. تأكّد من اختيار الأجزاء الصحيحة كلها.');
    }
    final out = File(outPath);
    if (await out.exists()) await out.delete();
    await tmp.rename(outPath);
  }

  static Future<bool> _startsWith(File f, List<int> magic) async {
    final raf = await f.open();
    try {
      final head = await raf.read(magic.length);
      if (head.length < magic.length) return false;
      for (var i = 0; i < magic.length; i++) {
        if (head[i] != magic[i]) return false;
      }
      return true;
    } finally {
      await raf.close();
    }
  }
}

class AssemblyError implements Exception {
  const AssemblyError(this.message);
  final String message;
  @override
  String toString() => message;
}
