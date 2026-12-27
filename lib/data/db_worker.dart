import 'dart:async';
import 'dart:isolate';

import 'registry_repository.dart';

/// عزلة واحدة دائمة تملك اتصال القراءة بالقاعدة: كل استعلام يمرّ عبرها فلا تتجمّد
/// الواجهة، ويبقى كاش صفحات SQLite دافئاً بين الاستعلامات (بخلاف فتح اتصال لكل طلب).
class DbWorker {
  DbWorker._(this._send, this._isolate, this._replies);

  final SendPort _send;
  final Isolate _isolate;
  final ReceivePort _replies;
  final _pending = <int, Completer<Object?>>{};
  var _next = 0;

  static Future<DbWorker> start(String dbPath) async {
    final ready = ReceivePort();
    final iso = await Isolate.spawn(_main, (ready.sendPort, dbPath), errorsAreFatal: false);
    final first = await ready.first;
    if (first is String) {
      iso.kill(priority: Isolate.immediate);
      throw StateError(first);
    }
    final replies = ReceivePort();
    final w = DbWorker._(first as SendPort, iso, replies);
    replies.listen(w._onReply);
    return w;
  }

  void _onReply(Object? msg) {
    final m = msg as List;
    final c = _pending.remove(m[0] as int);
    if (c == null) return;
    if (m[1] == true) {
      c.complete(m[2]);
    } else {
      c.completeError(StateError(m[2] as String));
    }
  }

  /// ينفّذ [fn] داخل العزلة على المستودع ويعيد ناتجه.
  Future<T> run<T>(T Function(RegistryRepository repo) fn) async {
    final id = _next++;
    final c = Completer<Object?>();
    _pending[id] = c;
    _send.send([id, fn, _replies.sendPort]);
    return (await c.future) as T;
  }

  void dispose() {
    _isolate.kill(priority: Isolate.immediate);
    _replies.close();
    for (final c in _pending.values) {
      c.completeError(StateError('أُغلقت القاعدة'));
    }
    _pending.clear();
  }

  static void _main((SendPort, String) args) {
    final (ready, path) = args;
    final RegistryRepository repo;
    try {
      repo = RegistryRepository.open(path);
    } catch (e) {
      ready.send('تعذّر فتح القاعدة: $e');
      return;
    }
    final inbox = ReceivePort();
    ready.send(inbox.sendPort);
    inbox.listen((msg) {
      final m = msg as List;
      final id = m[0] as int;
      final fn = m[1] as Object? Function(RegistryRepository);
      final reply = m[2] as SendPort;
      try {
        reply.send([id, true, fn(repo)]);
      } catch (e) {
        reply.send([id, false, '$e']);
      }
    });
  }
}
