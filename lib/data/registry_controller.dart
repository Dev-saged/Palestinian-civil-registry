import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:material_ui/material_ui.dart' show ThemeMode;

import '../app.dart';
import '../config/brand_config.dart';
import 'app_store.dart';
import 'db_worker.dart';
import 'prep_runner.dart';
import 'prep_task.dart';
import 'prepare_engine.dart';
import 'registry_repository.dart';

enum RegistryPhase { checking, empty, copying, preparing, failed, ready }

/// حالة القاعدة على الهاتف ومسار تجهيزها: اختيار → نسخ → تجميع → تحضير → جاهزة.
class RegistryController extends ChangeNotifier {
  RegistryPhase phase = RegistryPhase.checking;
  int step = 0;
  double fraction = 0;
  String detail = '';
  String? error;
  DbWorker? worker;
  int? personCount;
  int dbBytes = 0;

  /// بيانات المستخدم (مفضلة، ملاحظات، سجل، كاش). ذاكرة مؤقتة إن تعذّر فتح الملف.
  AppStore store = AppStore.memory();

  /// بصمة القاعدة الحالية لربط الكاش بها.
  String get fingerprint => '${_dbPath ?? ''}:$dbBytes';

  String? _dbPath;
  String? _tempDir;
  StreamSubscription<PrepEvent>? _sub;

  bool get hasDatabase => phase == RegistryPhase.ready && worker != null;

  /// ينفّذ استعلاماً سريعاً (بحث، بطاقة، شجرة، قرابة) في عزلة القاعدة.
  Future<T> run<T>(T Function(RegistryRepository r) fn) {
    final w = worker;
    if (w == null) return Future.error(StateError('لا قاعدة بيانات'));
    return w.run(fn);
  }

  /// الحسابات التي تمسح الجدول كله (إحصاءات، جودة، تصدير) في عزلة ثانية باتصال مستقل،
  /// فلا تنتظر عمليات البحث خلفها. نفس [key] أثناء التنفيذ يعيد نفس الطلب ولا يكرّره.
  DbWorker? _heavy;
  Future<DbWorker>? _heavyStarting;
  final _inflight = <String, Future<Object?>>{};

  Future<T> runHeavy<T>(T Function(RegistryRepository r) fn, {String? key}) {
    if (!hasDatabase || _dbPath == null) return Future.error(StateError('لا قاعدة بيانات'));
    if (key != null && _inflight[key] != null) return _inflight[key]!.then((v) => v as T);
    Future<T> go() async {
      final w = _heavy ?? await (_heavyStarting ??= DbWorker.start(_dbPath!));
      _heavy = w;
      _heavyStarting = null;
      return w.run(fn);
    }

    final f = go();
    if (key != null) {
      _inflight[key] = f;
      f.whenComplete(() => _inflight.remove(key)).ignore();
    }
    return f;
  }

  void _closeWorkers() {
    worker?.dispose();
    worker = null;
    _heavy?.dispose();
    _heavy = null;
    _heavyStarting = null;
    _inflight.clear();
  }

  Future<void> init() async {
    try {
      final support = await getApplicationSupportDirectory();
      final cache = await getTemporaryDirectory();
      _dbPath = '${support.path}/registry/${BrandConfig.dbFileName}';
      _tempDir = '${cache.path}/sqlite-tmp';
      try {
        store = AppStore.open('${support.path}/app_data.db');
        final t = store.setting('theme');
        if (t != null) themeMode.value = ThemeMode.values.firstWhere((m) => m.name == t, orElse: () => ThemeMode.system);
      } catch (_) {}
      try {
        FlutterForegroundTask.addTaskDataCallback(_onTask);
      } catch (_) {}
      // التجهيز يعمل في خدمة الخلفية: نتابعه فقط.
      if (await _serviceRunning()) return _set(RegistryPhase.preparing);
      final lastError = await _takeSavedError();
      final f = File(_dbPath!);
      if (!f.existsSync()) {
        if (lastError != null) {
          error = lastError;
          return _set(RegistryPhase.failed);
        }
        return _set(RegistryPhase.empty);
      }
      if (_isReady(f.path)) return await _open();
      if (lastError != null) {
        error = lastError;
        return _set(RegistryPhase.failed);
      }
      // تحضير سابق انقطع: يُستأنف وحده من آخر دفعة مكتملة.
      _start(const []);
    } catch (_) {
      _set(RegistryPhase.empty);
    }
  }

  static Future<bool> _serviceRunning() async {
    try {
      return await PrepService.running;
    } catch (_) {
      return false;
    }
  }

  static Future<String?> _takeSavedError() async {
    try {
      final e = await FlutterForegroundTask.getData<String>(key: 'prep_error');
      if (e != null) await FlutterForegroundTask.removeData(key: 'prep_error');
      return e;
    } catch (_) {
      return null;
    }
  }

  /// رسائل خدمة التجهيز.
  void _onTask(Object data) {
    if (data is! Map) return;
    if (data['s'] != null) {
      phase = RegistryPhase.preparing;
      step = data['s'] as int;
      fraction = (data['f'] as num).toDouble();
      detail = data['d'] as String;
      notifyListeners();
    } else if (data['done'] == true) {
      _open().catchError((Object err) {
        error = 'اكتمل التحضير لكن تعذّر فتح القاعدة: $err';
        _set(RegistryPhase.failed);
      });
    } else if (data['err'] != null) {
      error = data['err'] as String;
      _takeSavedError();
      _set(RegistryPhase.failed);
    }
  }

  bool _isReady(String path) {
    final db = sqlite3.open(path, mode: OpenMode.readOnly);
    try {
      return PrepareEngine.isReady(db);
    } catch (_) {
      return false;
    } finally {
      db.close();
    }
  }

  Future<void> _open() async {
    _closeWorkers();
    worker = await DbWorker.start(_dbPath!);
    dbBytes = File(_dbPath!).lengthSync();
    personCount = await worker!.run(_count);
    _set(RegistryPhase.ready);
  }

  static int _count(RegistryRepository r) => r.count();

  /// يحذف القاعدة من الهاتف (الملف الأصلي في الذاكرة لا يُمسّ).
  Future<void> deleteDatabase() async {
    _sub?.cancel();
    _closeWorkers();
    personCount = null;
    for (final s in ['', '-journal', '.part']) {
      final f = File('${_dbPath!}$s');
      if (f.existsSync()) f.deleteSync();
    }
    store.clearCache();
    _set(RegistryPhase.empty);
  }

  /// يختار المستخدم ملفاً واحداً أو عدة أجزاء أو ملفاً مضغوطاً.
  Future<void> pick() async {
    if (_dbPath == null) await init();
    if (_dbPath == null) return;
    _set(RegistryPhase.copying);
    try {
      final files = await FilePicker.pickFiles();
      final paths = [for (final f in files) if (f.path != null) f.path!];
      if (paths.isEmpty) {
        return _set(File(_dbPath!).existsSync() ? phaseAfterCancel : RegistryPhase.empty);
      }
      _closeWorkers();
      store.clearCache();
      _start(paths);
    } catch (e) {
      error = 'تعذّر فتح الملف: $e';
      _set(RegistryPhase.failed);
    }
  }

  RegistryPhase get phaseAfterCancel => worker != null ? RegistryPhase.ready : RegistryPhase.failed;

  /// يستأنف التحضير على الملف الموجود.
  void resume() {
    if (_dbPath != null && File(_dbPath!).existsSync()) {
      _start(const []);
    } else {
      pick();
    }
  }

  Future<void> _start(List<String> inputs) async {
    error = null;
    step = 0;
    fraction = 0;
    detail = '';
    _set(RegistryPhase.preparing);
    final job = PrepJob(inputs: inputs, dbPath: _dbPath!, tempDir: _tempDir!);
    try {
      await PrepService.start(job);
    } catch (_) {
      _runLocal(job);
    }
  }

  /// بديل داخل التطبيق إن لم تتوفر خدمة الخلفية.
  void _runLocal(PrepJob job) {
    _sub?.cancel();
    _sub = runPreparation(job).listen((e) {
      switch (e) {
        case PrepStep():
          step = e.step;
          fraction = e.fraction;
          detail = e.detail;
          notifyListeners();
        case PrepDone():
          _open().catchError((Object err) {
            error = 'اكتمل التحضير لكن تعذّر فتح القاعدة: $err';
            _set(RegistryPhase.failed);
          });
        case PrepFailed():
          error = e.message;
          _set(RegistryPhase.failed);
      }
    });
  }

  void _set(RegistryPhase p) {
    phase = p;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    try {
      FlutterForegroundTask.removeTaskDataCallback(_onTask);
    } catch (_) {}
    _closeWorkers();
    store.close();
    super.dispose();
  }
}
