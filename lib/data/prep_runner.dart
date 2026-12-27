import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:sqlite3/sqlite3.dart';

import 'db_assembler.dart';
import 'prepare_engine.dart';

/// حدث من عامل التحضير. [step] صفر للتجميع، ثم 1.. لمراحل [PrepStage].
sealed class PrepEvent {
  const PrepEvent();
}

class PrepStep extends PrepEvent {
  const PrepStep(this.step, this.fraction, this.detail);
  final int step;
  final double fraction;
  final String detail;
}

class PrepDone extends PrepEvent {
  const PrepDone();
}

class PrepFailed extends PrepEvent {
  const PrepFailed(this.message);
  final String message;
}

/// عدد الخطوات الظاهرة للمستخدم: تجميع الملف + مراحل التحضير.
int get prepStepCount => PrepStage.values.length + 1;

String prepStepLabel(int step) =>
    step == 0 ? 'تجهيز الملف' : PrepStage.values[step - 1].label;

class PrepJob {
  const PrepJob({
    required this.inputs,
    required this.dbPath,
    required this.tempDir,
    this.deleteInputs = true,
  });

  /// فارغة = القاعدة موجودة في [dbPath] ونستأنف تحضيرها فقط.
  final List<String> inputs;
  final String dbPath;
  final String tempDir;
  final bool deleteInputs;
}

/// يشغّل التجميع والتحضير في عزلة منفصلة: الواجهة لا تتجمّد مهما طال العمل.
Stream<PrepEvent> runPreparation(PrepJob job) {
  final controller = StreamController<PrepEvent>();
  final port = ReceivePort();
  Isolate? iso;
  port.listen((msg) {
    if (msg is! List) return;
    switch (msg[0]) {
      case 'p':
        controller.add(PrepStep(msg[1] as int, msg[2] as double, msg[3] as String));
      case 'done':
        controller.add(const PrepDone());
        port.close();
        controller.close();
      case 'err':
        controller.add(PrepFailed(msg[1] as String));
        port.close();
        controller.close();
    }
  });
  Isolate.spawn(_entry, (port.sendPort, job), errorsAreFatal: true).then((i) => iso = i,
      onError: (Object e) {
    controller.add(PrepFailed('تعذّر بدء العمل في الخلفية: $e'));
    port.close();
    controller.close();
  });
  controller.onCancel = () {
    iso?.kill(priority: Isolate.immediate);
    port.close();
  };
  return controller.stream;
}

Future<void> _entry((SendPort, PrepJob) args) async {
  final (out, job) = args;
  try {
    await prepareSync(job, (step, f, d) => out.send(['p', step, f, d]));
    out.send(['done']);
  } on AssemblyError catch (e) {
    out.send(['err', e.message]);
  } on PrepError catch (e) {
    out.send(['err', e.message]);
  } on SqliteException catch (e) {
    out.send(['err', _sqliteMessage(e)]);
  } on FileSystemException catch (e) {
    final full = e.osError?.errorCode == 28;
    out.send(['err', full ? 'المساحة على الهاتف لا تكفي. حرّر مساحة ثم أعد المحاولة، سيُستأنف من حيث توقف.' : 'خطأ في الملفات: ${e.message}']);
  } catch (e) {
    out.send(['err', 'خطأ غير متوقع: $e']);
  }
}

/// نفس العمل بلا عزلة — للاختبارات ولمن يملك عزلته الخاصة.
Future<void> prepareSync(PrepJob job, void Function(int step, double f, String d) report) async {
  if (job.inputs.isNotEmpty) {
    report(0, 0, '');
    await DbAssembler.assemble(job.inputs, job.dbPath,
        deleteInputs: job.deleteInputs,
        onProgress: (d, t) => report(0, t == 0 ? 1 : d / t, ''));
  }
  report(0, 1, '');
  await Directory(job.tempDir).create(recursive: true);
  sqlite3.tempDirectory = job.tempDir;
  final db = sqlite3.open(job.dbPath, mode: OpenMode.readWrite);
  try {
    PrepareEngine(db, onProgress: (p) => report(p.stage.index + 1, p.fraction, p.detail)).run();
  } finally {
    db.close();
  }
}

String _sqliteMessage(SqliteException e) {
  final code = e.extendedResultCode & 0xFF;
  return switch (code) {
    13 => 'المساحة على الهاتف لا تكفي. حرّر مساحة ثم أعد المحاولة، سيُستأنف من حيث توقف.',
    11 || 26 => 'الملف تالف أو ليس قاعدة بيانات. جرّب نسخة أخرى من الملف.',
    _ => 'خطأ في القاعدة: ${e.message}',
  };
}
