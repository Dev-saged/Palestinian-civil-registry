import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import '../config/brand_config.dart';
import 'app_store.dart';
import 'db_worker.dart';
import 'prep_runner.dart';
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

  /// ينفّذ استعلاماً في عزلة القاعدة.
  Future<T> run<T>(T Function(RegistryRepository r) fn) {
    final w = worker;
    if (w == null) return Future.error(StateError('لا قاعدة بيانات'));
    return w.run(fn);
  }

  Future<void> init() async {
    try {
      final support = await getApplicationSupportDirectory();
      final cache = await getTemporaryDirectory();
      _dbPath = '${support.path}/registry/${BrandConfig.dbFileName}';
      _tempDir = '${cache.path}/sqlite-tmp';
      try {
        store = AppStore.open('${support.path}/app_data.db');
      } catch (_) {}
      final f = File(_dbPath!);
      if (!f.existsSync()) return _set(RegistryPhase.empty);
      if (_isReady(f.path)) return await _open();
      // تحضير سابق انقطع: يُستأنف وحده من آخر دفعة مكتملة.
      _start(const []);
    } catch (_) {
      _set(RegistryPhase.empty);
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
    worker?.dispose();
    worker = await DbWorker.start(_dbPath!);
    dbBytes = File(_dbPath!).lengthSync();
    personCount = await worker!.run(_count);
    _set(RegistryPhase.ready);
  }

  static int _count(RegistryRepository r) => r.count();

  /// يحذف القاعدة من الهاتف (الملف الأصلي في الذاكرة لا يُمسّ).
  Future<void> deleteDatabase() async {
    _sub?.cancel();
    worker?.dispose();
    worker = null;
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
      worker?.dispose();
      worker = null;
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

  void _start(List<String> inputs) {
    error = null;
    step = 0;
    fraction = 0;
    detail = '';
    _set(RegistryPhase.preparing);
    _sub?.cancel();
    _sub = runPreparation(PrepJob(inputs: inputs, dbPath: _dbPath!, tempDir: _tempDir!))
        .listen((e) {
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
    worker?.dispose();
    store.close();
    super.dispose();
  }
}
