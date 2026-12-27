import 'package:sqlite3/sqlite3.dart';

import '../core/arabic.dart';

/// مراحل تحضير القاعدة بالترتيب. كل مرحلة تفحص ما أُنجز قبل أن تبدأ، فالقاعدة
/// المحضّرة مسبقاً (citizenDB_محسّنة) تمرّ عليها كلها في ثوانٍ، والقاعدة الخام
/// تُحضَّر كاملة، وأي انقطاع يُستأنف من آخر دفعة مكتملة.
enum PrepStage {
  schema('فحص البنية'),
  coreIndexes('الفهارس الأساسية'),
  normalize('توحيد الأسماء'),
  fts('فهرس البحث الجزئي'),
  extended('القرابة الممتدة'),
  finalize('اللمسة الأخيرة');

  const PrepStage(this.label);
  final String label;
}

class PrepProgress {
  const PrepProgress(this.stage, this.fraction, [this.detail = '']);
  final PrepStage stage;
  final double fraction;
  final String detail;
}

class PrepError implements Exception {
  const PrepError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// منقول عن optimize_db.py مع فرقين مقصودين للهاتف: كل خطوة ثقيلة مقسّمة على
/// دفعات بحسب rowid (تقدّم حقيقي واستئناف)، ولا VACUUM لأنه يحتاج ضعف المساحة.
class PrepareEngine {
  PrepareEngine(this.db, {this.onProgress, this.chunk = 40000});

  final Database db;
  final void Function(PrepProgress)? onProgress;
  final int chunk;

  static const personsRequired = [
    'CI_ID_NUM', 'CI_FIRST_ARB', 'CI_FATHER_ARB', 'CI_GRAND_FATHER_ARB',
    'CI_FAMILY_ARB', 'MOTHER_NAME1', 'CI_SEX_CD',
  ];
  static const relationsRequired = ['CF_ID_NUM', 'CF_ID_RELATIVE', 'CF_RELATIVE_CD'];
  static const normPairs = [
    ('CI_FIRST_ARB', 'CI_FIRST_N'), ('CI_FATHER_ARB', 'CI_FATHER_N'),
    ('CI_GRAND_FATHER_ARB', 'CI_GRAND_N'), ('CI_FAMILY_ARB', 'CI_FAMILY_N'),
    ('MOTHER_NAME1', 'MOTHER_N'),
  ];
  static const extLegend = {
    101: 'الجد لأبيه', 102: 'الجدة لأبيه', 103: 'الجد لأمه', 104: 'الجدة لأمه',
    105: 'العم', 106: 'العمة', 107: 'الخال', 108: 'الخالة',
    111: 'ابن العم', 112: 'بنت العم', 113: 'ابن العمة', 114: 'بنت العمة',
    121: 'ابن الخال', 122: 'بنت الخال', 123: 'ابن الخالة', 124: 'بنت الخالة',
  };

  /// يرتفع كلما أُضيف للتحضير ما يلزم القواعد المحضّرة سابقاً (فهرس جديد مثلاً).
  static const version = 2;

  /// هل القاعدة جاهزة للبحث بلا أي تحضير؟
  static bool isReady(Database db) {
    if (!_tableExists(db, '_AppPrep')) return false;
    final r = db.select("SELECT done, last_id FROM _AppPrep WHERE stage='ready'");
    return r.isNotEmpty && r.first['done'] == 1 && ((r.first['last_id'] as int?) ?? 1) >= version;
  }

  void run() {
    db.execute('PRAGMA journal_mode=TRUNCATE');
    db.execute('PRAGMA synchronous=NORMAL');
    db.execute('PRAGMA cache_size=-65536');
    db.execute('PRAGMA temp_store=FILE');
    db.execute('PRAGMA mmap_size=0');
    db.createFunction(
      functionName: 'fold_ar',
      argumentCount: const AllowedArgumentCount(1),
      deterministic: true,
      function: (args) {
        final v = args[0];
        return v is String ? fold(v) : v;
      },
    );
    db.execute('CREATE TABLE IF NOT EXISTS _AppPrep ('
        'stage TEXT PRIMARY KEY, last_id INTEGER, done INTEGER NOT NULL DEFAULT 0)');

    _schema();
    _coreIndexes();
    _normalize();
    _fts();
    _extended();
    _finalize();
  }

  // ── المراحل ──────────────────────────────────────────────────────────

  void _schema() {
    _report(PrepStage.schema, 0);
    for (final (table, cols) in [
      ('persons', personsRequired),
      ('Relations', relationsRequired),
    ]) {
      if (!_tableExists(db, table)) {
        throw PrepError('الجدول $table غير موجود. هذه ليست قاعدة السجل المدني المتوقعة.');
      }
      final have = _columns(table);
      final missing = cols.where((c) => !have.contains(c)).toList();
      if (missing.isNotEmpty) {
        throw PrepError('أعمدة ناقصة في $table: ${missing.join('، ')}');
      }
    }
    _report(PrepStage.schema, 1);
  }

  void _coreIndexes() {
    const idx = [
      ('idx_p_id', 'persons', 'CI_ID_NUM'),
      ('idx_rel_idnum', 'Relations', 'CF_ID_NUM'),
      ('idx_rel_relative', 'Relations', 'CF_ID_RELATIVE'),
      ('idx_rel_code', 'Relations', 'CF_RELATIVE_CD'),
      ('idx_p_family', 'persons', 'CI_FAMILY_ARB'),
      ('idx_p_first', 'persons', 'CI_FIRST_ARB'),
      ('idx_p_father', 'persons', 'CI_FATHER_ARB'),
      ('idx_p_grand', 'persons', 'CI_GRAND_FATHER_ARB'),
      ('idx_p_mother', 'persons', 'MOTHER_NAME1'),
      ('idx_p_region', 'persons', 'CITTTTY'),
      ('idx_p_dead', 'persons', 'CI_DEAD_DT'),
    ];
    for (var i = 0; i < idx.length; i++) {
      final (name, table, col) = idx[i];
      _report(PrepStage.coreIndexes, i / idx.length, col);
      if (!_hasIndexOn(table, col)) {
        db.execute('CREATE INDEX IF NOT EXISTS $name ON $table([$col])');
      }
    }
    _report(PrepStage.coreIndexes, 1);
  }

  void _normalize() {
    final have = _columns('persons');
    for (final (_, dst) in normPairs) {
      if (!have.contains(dst)) db.execute('ALTER TABLE persons ADD COLUMN [$dst] TEXT');
    }
    final set = normPairs.map((p) => '[${p.$2}]=fold_ar([${p.$1}])').join(', ');
    final filled = !_isDone('normalize') && !_inProgress('normalize') && _normalizedLooksFilled();
    if (!filled) {
      _chunked('normalize', 'persons', PrepStage.normalize, 0, 0.85,
          'UPDATE persons SET $set WHERE rowid BETWEEN ? AND ?');
    }
    for (var i = 0; i < normPairs.length; i++) {
      final dst = normPairs[i].$2;
      _report(PrepStage.normalize, 0.85 + 0.15 * i / normPairs.length, dst);
      if (!_hasIndexOn('persons', dst)) {
        db.execute('CREATE INDEX IF NOT EXISTS idx_p_${dst.toLowerCase()} ON persons([$dst])');
      }
    }
    _report(PrepStage.normalize, 1);
  }

  bool _normalizedLooksFilled() {
    final r = db.select('SELECT EXISTS(SELECT 1 FROM persons '
        "WHERE CI_FIRST_N IS NULL AND CI_FIRST_ARB IS NOT NULL AND CI_FIRST_ARB <> '') AS gap");
    return r.first['gap'] == 0;
  }

  void _fts() {
    _report(PrepStage.fts, 0);
    if (!_tableExists(db, 'persons_fts')) {
      _tx(() {
        db.execute('CREATE VIRTUAL TABLE persons_fts USING fts5('
            'CI_FIRST_N, CI_FATHER_N, CI_GRAND_N, CI_FAMILY_N, MOTHER_N, '
            "content='persons', content_rowid='rowid', tokenize='trigram')");
        db.execute("INSERT INTO persons_fts(persons_fts) VALUES('rebuild')");
      });
    }
    _report(PrepStage.fts, 1);
  }

  void _extended() {
    _report(PrepStage.extended, 0);
    final complete = _tableExists(db, 'ExtendedRelations') &&
        _hasIndexOn('ExtendedRelations', 'person_id') &&
        !_inProgressPrefix('ext:');
    if (complete || _isDone('extended')) {
      _report(PrepStage.extended, 1);
      return;
    }

    // نسخة 0.3.1 بنت الجدول بمفتاح أساسي مركّب: كل إدراج كان يبحث في فهرس عملاق
    // فيتباطأ كلما كبر. إن وُجد منها بناء غير مكتمل يُبدأ من جديد بالمخطط السريع.
    if (db.select("SELECT 1 FROM sqlite_master WHERE name='sqlite_autoindex_ExtendedRelations_1'").isNotEmpty &&
        db.select("SELECT 1 FROM sqlite_master WHERE name='idx_ext_person'").isEmpty) {
      db.execute('DROP TABLE ExtendedRelations');
      db.execute("DELETE FROM _AppPrep WHERE stage LIKE 'ext:%'");
    }
    // بلا مفتاح ولا فهارس أثناء البناء: الإدراج إلحاق متتابع في آخر الملف (أسرع بكثير)،
    // والفهرسان يُبنيان مرة واحدة بالترتيب في النهاية. يوفّر أيضاً مساحة فهرس كامل.
    db.execute('CREATE TABLE IF NOT EXISTS ExtendedRelations ('
        'person_id INTEGER NOT NULL, relative_id INTEGER NOT NULL, relation_type INTEGER NOT NULL)');

    // جداول مساعدة دائمة (لا مؤقتة) حتى يثبت rowid بين محاولة وأخرى فيصحّ الاستئناف.
    _tx(() {
      db.execute('CREATE TABLE IF NOT EXISTS _prep_father AS '
          'SELECT DISTINCT CF_ID_NUM person, CF_ID_RELATIVE parent FROM Relations WHERE CF_RELATIVE_CD IN (1,11)');
      db.execute('CREATE TABLE IF NOT EXISTS _prep_mother AS '
          'SELECT DISTINCT CF_ID_NUM person, CF_ID_RELATIVE parent FROM Relations WHERE CF_RELATIVE_CD IN (2,12)');
      for (final t in ['_prep_father', '_prep_mother']) {
        db.execute('CREATE INDEX IF NOT EXISTS ${t}_p ON $t(person)');
        db.execute('CREATE INDEX IF NOT EXISTS ${t}_pa ON $t(parent)');
      }
      // جنس كل شخص في جدول صغير مضغوط يبقى في الذاكرة: بدل قراءة صفحة كاملة من
      // persons (صفوف عريضة متفرّقة في ملف بالغيغابايتات) لكل صف قرابة.
      if (!_tableExists(db, '_prep_sex')) {
        db.execute('CREATE TABLE _prep_sex (id INTEGER PRIMARY KEY, s INTEGER NOT NULL) WITHOUT ROWID');
        db.execute("INSERT OR IGNORE INTO _prep_sex SELECT CI_ID_NUM, "
            "CASE CI_SEX_CD WHEN 'ذكر' THEN 1 WHEN 'أنثى' THEN 2 ELSE 0 END "
            'FROM persons WHERE CI_ID_NUM IS NOT NULL');
      }
    });
    _report(PrepStage.extended, 0.04, 'الآباء والأمهات');

    const ins = 'INSERT OR IGNORE INTO ExtendedRelations';
    final gp = [
      ('ext:101', '_prep_father', '_prep_father', 101),
      ('ext:102', '_prep_father', '_prep_mother', 102),
      ('ext:103', '_prep_mother', '_prep_father', 103),
      ('ext:104', '_prep_mother', '_prep_mother', 104),
    ];
    for (var i = 0; i < gp.length; i++) {
      final (key, me, up, code) = gp[i];
      _chunked(key, me, PrepStage.extended, 0.04 + 0.04 * i, 0.04,
          '$ins SELECT DISTINCT me.person, gp.parent, $code FROM $me me '
          'JOIN $up gp ON gp.person = me.parent WHERE me.rowid BETWEEN ? AND ?',
          detail: extLegend[code]!);
    }

    _tx(() {
      db.execute('CREATE TABLE IF NOT EXISTS _prep_pat_ua AS '
          'SELECT DISTINCT me.person AS person, sib.person AS ua FROM _prep_father me '
          'JOIN _prep_father dp ON dp.person = me.parent '
          'JOIN _prep_father sib ON sib.parent = dp.parent AND sib.person != me.parent');
      db.execute('CREATE TABLE IF NOT EXISTS _prep_mat_ua AS '
          'SELECT DISTINCT me.person AS person, sib.person AS ua FROM _prep_mother me '
          'JOIN _prep_father mp ON mp.person = me.parent '
          'JOIN _prep_father sib ON sib.parent = mp.parent AND sib.person != me.parent');
      for (final t in ['_prep_pat_ua', '_prep_mat_ua']) {
        db.execute('CREATE INDEX IF NOT EXISTS ${t}_ua ON $t(ua)');
      }
    });
    _report(PrepStage.extended, 0.24, 'الأعمام والأخوال');

    _chunked('ext:105', '_prep_pat_ua', PrepStage.extended, 0.26, 0.08,
        '$ins SELECT DISTINCT u.person, u.ua, CASE WHEN x.s=1 THEN 105 ELSE 106 END '
        'FROM _prep_pat_ua u JOIN _prep_sex x ON x.id = u.ua WHERE u.rowid BETWEEN ? AND ?',
        detail: 'الأعمام والعمّات');
    _chunked('ext:107', '_prep_mat_ua', PrepStage.extended, 0.34, 0.08,
        '$ins SELECT DISTINCT u.person, u.ua, CASE WHEN x.s=1 THEN 107 ELSE 108 END '
        'FROM _prep_mat_ua u JOIN _prep_sex x ON x.id = u.ua WHERE u.rowid BETWEEN ? AND ?',
        detail: 'الأخوال والخالات');

    for (final (key, table, base, start, label) in [
      ('ext:111', '_prep_pat_ua', 110, 0.42, 'أبناء العم والعمّة'),
      ('ext:121', '_prep_mat_ua', 120, 0.68, 'أبناء الخال والخالة'),
    ]) {
      _chunked(key, table, PrepStage.extended, start, 0.26,
          '$ins SELECT DISTINCT u.person, c.person, '
          '$base + CASE WHEN xu.s=1 THEN 0 ELSE 2 END + CASE WHEN xc.s=1 THEN 1 ELSE 2 END '
          'FROM $table u JOIN _prep_father c ON c.parent = u.ua '
          'JOIN _prep_sex xu ON xu.id = u.ua JOIN _prep_sex xc ON xc.id = c.person '
          'WHERE u.rowid BETWEEN ? AND ? AND xu.s > 0 AND xc.s > 0',
          detail: label);
    }

    _report(PrepStage.extended, 0.95, 'فهرسة القرابة');
    _tx(() {
      db.execute('DROP TABLE IF EXISTS ExtendedRelationLegend');
      db.execute('CREATE TABLE ExtendedRelationLegend (code INTEGER PRIMARY KEY, label_ar TEXT)');
      final st = db.prepare('INSERT INTO ExtendedRelationLegend VALUES (?, ?)');
      extLegend.forEach((k, v) => st.execute([k, v]));
      st.close();
      db.execute('CREATE INDEX IF NOT EXISTS idx_ext_person ON ExtendedRelations(person_id)');
      db.execute('CREATE INDEX IF NOT EXISTS idx_ext_relative ON ExtendedRelations(relative_id)');
      for (final t in ['_prep_father', '_prep_mother', '_prep_pat_ua', '_prep_mat_ua', '_prep_sex']) {
        db.execute('DROP TABLE IF EXISTS $t');
      }
      db.execute("DELETE FROM _AppPrep WHERE stage LIKE 'ext:%'");
      _mark('extended', done: true);
    });
    _report(PrepStage.extended, 1);
  }

  void _finalize() {
    _report(PrepStage.finalize, 0);
    if (!_tableExists(db, 'sqlite_stat1')) {
      db.execute('ANALYZE');
    } else {
      for (final i in ['idx_p_region', 'idx_p_dead']) {
        if (db.select("SELECT 1 FROM sqlite_stat1 WHERE idx=?", [i]).isEmpty &&
            db.select("SELECT 1 FROM sqlite_master WHERE name=?", [i]).isNotEmpty) {
          db.execute('ANALYZE $i');
        }
      }
    }
    _mark('ready', lastId: version, done: true);
    db.execute('PRAGMA journal_mode=DELETE');
    _report(PrepStage.finalize, 1);
  }

  // ── أدوات ────────────────────────────────────────────────────────────

  /// ينفّذ [sql] (فيه `BETWEEN ? AND ?` على rowid الجدول [table]) على دفعات،
  /// ويحفظ آخر rowid مكتمل في نفس معاملة الدفعة: الانقطاع لا يكرّر ولا يُسقط.
  void _chunked(String key, String table, PrepStage stage, double from, double span, String sql,
      {String detail = ''}) {
    if (_isDone(key)) return;
    final b = db.select('SELECT MIN(rowid) lo, MAX(rowid) hi FROM $table').first;
    final lo = b['lo'] as int?;
    final hi = b['hi'] as int?;
    if (lo == null || hi == null) {
      _mark(key, done: true);
      return;
    }
    final saved = db.select('SELECT last_id FROM _AppPrep WHERE stage=?', [key]);
    var cur = saved.isNotEmpty && saved.first['last_id'] != null
        ? (saved.first['last_id'] as int) + 1
        : lo;
    final st = db.prepare(sql);
    final step = key.startsWith('ext:') ? chunk * 5 : chunk;
    final started = DateTime.now();
    final first = cur;
    try {
      while (cur <= hi) {
        final end = cur + step - 1;
        _tx(() {
          st.execute([cur, end]);
          _mark(key, lastId: end);
        });
        cur = end + 1;
        final f = ((cur - lo) / (hi - lo + 1)).clamp(0.0, 1.0);
        _report(stage, from + span * f, _eta(detail, started, (cur - first) / (hi - first + 1)));
      }
    } finally {
      st.close();
    }
    _mark(key, done: true);
  }

  /// «أبناء العم — باقي نحو 4 دقائق» بعد أن تمضي ثوانٍ تكفي لتقدير معقول.
  static String _eta(String detail, DateTime started, double done) {
    final secs = DateTime.now().difference(started).inMilliseconds / 1000;
    if (done <= 0.02 || secs < 5) return detail;
    final left = (secs / done - secs).round();
    final txt = left < 60 ? 'أقل من دقيقة' : 'نحو ${(left / 60).ceil()} دقيقة';
    return detail.isEmpty ? 'باقي $txt' : '$detail — باقي $txt';
  }

  void _tx(void Function() body) {
    db.execute('BEGIN');
    try {
      body();
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  void _mark(String stage, {int? lastId, bool done = false}) {
    db.execute(
        'INSERT INTO _AppPrep(stage, last_id, done) VALUES(?, ?, ?) '
        'ON CONFLICT(stage) DO UPDATE SET last_id=excluded.last_id, done=excluded.done',
        [stage, lastId, done ? 1 : 0]);
  }

  bool _isDone(String stage) {
    final r = db.select('SELECT done FROM _AppPrep WHERE stage=?', [stage]);
    return r.isNotEmpty && r.first['done'] == 1;
  }

  bool _inProgress(String stage) =>
      db.select('SELECT 1 FROM _AppPrep WHERE stage=? AND done=0', [stage]).isNotEmpty;

  bool _inProgressPrefix(String prefix) =>
      db.select("SELECT 1 FROM _AppPrep WHERE stage LIKE ? AND done=0", ['$prefix%']).isNotEmpty;

  static bool _tableExists(Database db, String name) => db.select(
      "SELECT 1 FROM sqlite_master WHERE type='table' AND name=?", [name]).isNotEmpty;

  Set<String> _columns(String table) =>
      {for (final r in db.select('PRAGMA table_info($table)')) r['name'] as String};

  /// يكفي أي فهرس يبدأ بالعمود (بأي اسم)، أو مفتاح أساسي صحيح عليه.
  bool _hasIndexOn(String table, String col) {
    for (final r in db.select('PRAGMA table_info($table)')) {
      if (r['name'] == col && r['pk'] == 1 &&
          (r['type'] as String? ?? '').toUpperCase() == 'INTEGER') {
        return true;
      }
    }
    for (final idx in db.select('PRAGMA index_list($table)')) {
      final info = db.select("PRAGMA index_info('${idx['name']}')");
      for (final c in info) {
        if (c['seqno'] == 0 && c['name'] == col) return true;
      }
    }
    return false;
  }

  void _report(PrepStage s, double f, [String d = '']) =>
      onProgress?.call(PrepProgress(s, f, d));
}
