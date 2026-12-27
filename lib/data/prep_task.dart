import 'dart:async';
import 'dart:convert';

import 'package:flutter_foreground_task/flutter_foreground_task.dart';

import 'db_assembler.dart';
import 'prep_runner.dart';
import 'prepare_engine.dart';

/// تجهيز القاعدة داخل خدمة أندرويد أمامية لها محرّكها الخاص: يستمر العمل والشاشة
/// مطفأة، والتطبيق في الخلفية، وحتى بعد إغلاقه من قائمة التطبيقات الأخيرة، مع
/// إشعار يعرض النسبة. ينتهي فيوقف الخدمة وحده.
class PrepService {
  const PrepService._();

  static const jobKey = 'prep_job';

  static void init() {
    FlutterForegroundTask.init(
      androidNotificationOptions: AndroidNotificationOptions(
        channelId: 'prep',
        channelName: 'تجهيز قاعدة السجل',
        channelDescription: 'يظهر أثناء تجهيز القاعدة في الخلفية',
        onlyAlertOnce: true,
      ),
      iosNotificationOptions: const IOSNotificationOptions(showNotification: false),
      foregroundTaskOptions: ForegroundTaskOptions(
        eventAction: ForegroundTaskEventAction.nothing(),
        allowWakeLock: true,
        allowAutoRestart: true,
        stopWithTask: false,
      ),
    );
  }

  static Future<bool> get running => FlutterForegroundTask.isRunningService;

  /// يبدأ الخدمة. يرمي إن لم تتوفر (اختبارات، أو منصة بلا خدمات) فيعمل المتحكم داخل التطبيق.
  static Future<void> start(PrepJob job) async {
    final perm = await FlutterForegroundTask.checkNotificationPermission();
    if (perm != NotificationPermission.granted) {
      await FlutterForegroundTask.requestNotificationPermission();
    }
    init();
    await FlutterForegroundTask.saveData(
        key: jobKey,
        value: jsonEncode({'inputs': job.inputs, 'db': job.dbPath, 'tmp': job.tempDir}));
    if (await FlutterForegroundTask.isRunningService) return;
    await FlutterForegroundTask.startService(
      serviceId: 3101,
      notificationTitle: 'تجهيز قاعدة السجل',
      notificationText: 'يبدأ…',
      callback: prepTaskCallback,
    );
  }
}

@pragma('vm:entry-point')
void prepTaskCallback() => FlutterForegroundTask.setTaskHandler(_PrepHandler());

class _PrepHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async {
    unawaited(_run());
  }

  Future<void> _run() async {
    final raw = await FlutterForegroundTask.getData<String>(key: PrepService.jobKey);
    if (raw == null) {
      await FlutterForegroundTask.stopService();
      return;
    }
    final m = jsonDecode(raw) as Map<String, Object?>;
    var inputs = (m['inputs'] as List).cast<String>();
    final job = PrepJob(inputs: inputs, dbPath: m['db'] as String, tempDir: m['tmp'] as String);
    var lastPct = -1;
    try {
      await prepareSync(job, (step, f, d) {
        // التجميع انتهى: الاستئناف بعد إعادة تشغيل الخدمة يبدأ من القاعدة لا من الملفات.
        if (step >= 1 && inputs.isNotEmpty) {
          inputs = const [];
          FlutterForegroundTask.saveData(
              key: PrepService.jobKey,
              value: jsonEncode({'inputs': const <String>[], 'db': job.dbPath, 'tmp': job.tempDir}));
        }
        FlutterForegroundTask.sendDataToMain(<String, Object>{'s': step, 'f': f, 'd': d});
        final pct = ((step + f) / prepStepCount * 100).floor();
        if (pct != lastPct) {
          lastPct = pct;
          FlutterForegroundTask.updateService(
            notificationTitle: 'تجهيز قاعدة السجل — $pct%',
            notificationText: d.isEmpty ? prepStepLabel(step) : '${prepStepLabel(step)} · $d',
          );
        }
      });
      await FlutterForegroundTask.removeData(key: PrepService.jobKey);
      FlutterForegroundTask.sendDataToMain(<String, Object>{'done': true});
    } catch (e) {
      final msg = e is AssemblyError || e is PrepError ? e.toString() : 'توقف التجهيز: $e';
      await FlutterForegroundTask.saveData(key: 'prep_error', value: msg);
      FlutterForegroundTask.sendDataToMain(<String, Object>{'err': msg});
    }
    await FlutterForegroundTask.stopService();
  }

  @override
  void onRepeatEvent(DateTime timestamp) {}

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {}
}
