import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';

/// بيانات المستخدم الصغيرة على الهاتف — منفصلة عن قاعدة السجل (التي تُفتح للقراءة فقط):
/// المفضلة، الملاحظات، سجل البحث، وكاش الإحصاءات والجودة.
class AppStore {
  AppStore(this.db) {
    db.execute('''
CREATE TABLE IF NOT EXISTS favorites (id TEXT PRIMARY KEY, name TEXT NOT NULL, added INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS notes (id TEXT PRIMARY KEY, body TEXT NOT NULL, updated INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS log (q TEXT PRIMARY KEY, at INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS kv (k TEXT PRIMARY KEY, v TEXT NOT NULL);
''');
  }

  factory AppStore.open(String path) => AppStore(sqlite3.open(path));
  factory AppStore.memory() => AppStore(sqlite3.openInMemory());

  final Database db;
  static int get _now => DateTime.now().millisecondsSinceEpoch;

  // المفضلة
  bool isFavorite(String id) => db.select('SELECT 1 FROM favorites WHERE id=?', [id]).isNotEmpty;

  void setFavorite(String id, String name, bool on) => on
      ? db.execute('INSERT OR REPLACE INTO favorites VALUES (?, ?, ?)', [id, name, _now])
      : db.execute('DELETE FROM favorites WHERE id=?', [id]);

  List<(String id, String name)> favorites() => [
        for (final r in db.select('SELECT id, name FROM favorites ORDER BY added DESC'))
          (r['id'] as String, r['name'] as String)
      ];

  // الملاحظات
  String note(String id) =>
      (db.select('SELECT body FROM notes WHERE id=?', [id]).firstOrNull?['body'] as String?) ?? '';

  void setNote(String id, String body) => body.trim().isEmpty
      ? db.execute('DELETE FROM notes WHERE id=?', [id])
      : db.execute('INSERT OR REPLACE INTO notes VALUES (?, ?, ?)', [id, body.trim(), _now]);

  Set<String> notedIds() => {for (final r in db.select('SELECT id FROM notes')) r['id'] as String};

  // سجل البحث: آخر 30 بحثاً مختلفاً
  void logSearch(String q) {
    final t = q.trim();
    if (t.isEmpty) return;
    db.execute('INSERT OR REPLACE INTO log VALUES (?, ?)', [t, _now]);
    db.execute('DELETE FROM log WHERE q NOT IN (SELECT q FROM log ORDER BY at DESC LIMIT 30)');
  }

  List<String> recentSearches([int n = 8]) =>
      [for (final r in db.select('SELECT q FROM log ORDER BY at DESC LIMIT ?', [n])) r['q'] as String];

  void clearLog() => db.execute('DELETE FROM log');

  // كاش بقيمة مربوطة ببصمة القاعدة: تتغيّر القاعدة ← يُعاد الحساب.
  Object? cached(String key, String fingerprint) {
    final r = db.select('SELECT v FROM kv WHERE k=?', [key]).firstOrNull;
    if (r == null) return null;
    final m = jsonDecode(r['v'] as String) as Map<String, Object?>;
    return m['fp'] == fingerprint ? m['data'] : null;
  }

  void putCache(String key, String fingerprint, Object? data) => db.execute(
      'INSERT OR REPLACE INTO kv VALUES (?, ?)', [key, jsonEncode({'fp': fingerprint, 'data': data})]);

  String? setting(String k) => db.select('SELECT v FROM kv WHERE k=?', ['set:$k']).firstOrNull?['v'] as String?;

  void setSetting(String k, String v) => db.execute('INSERT OR REPLACE INTO kv VALUES (?, ?)', ['set:$k', v]);

  void clearCache() => db.execute("DELETE FROM kv WHERE k LIKE 'cache:%'");

  void close() => db.close();
}
