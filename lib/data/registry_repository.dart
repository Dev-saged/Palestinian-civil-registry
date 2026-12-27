import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:sqlite3/sqlite3.dart';

import '../core/arabic.dart';

/// سجل شخص كما هو مخزّن. الأسماء تُعرض كما هي حرفياً؛ التطبيع للبحث فقط.
class Person {
  const Person({
    required this.id,
    required this.first,
    required this.father,
    required this.grand,
    required this.family,
    required this.mother,
    required this.birth,
    required this.death,
    required this.sex,
    required this.region,
    required this.city,
    this.street = '',
    this.house = '',
    this.birthPlace = '',
    this.personal = '',
  });

  factory Person.fromRow(Row r) {
    String s(String k) {
      final v = r.containsKey(k) ? r[k] : null;
      final t = v?.toString().trim() ?? '';
      return isBlankField(t) ? '' : t;
    }

    return Person(
      id: pad9(s('CI_ID_NUM')),
      first: s('CI_FIRST_ARB'),
      father: s('CI_FATHER_ARB'),
      grand: s('CI_GRAND_FATHER_ARB'),
      family: s('CI_FAMILY_ARB'),
      mother: s('MOTHER_NAME1'),
      birth: s('CI_BIRTH_DT'),
      death: s('CI_DEAD_DT'),
      sex: s('CI_SEX_CD'),
      region: s('CITTTTY'),
      city: s('CITY'),
      street: s('STREET'),
      house: s('HOUSE_NO'),
      birthPlace: s('CI_BIRTH_CD'),
      personal: s('CI_PERSONAL_CD'),
    );
  }

  final String id, first, father, grand, family, mother, birth, death, sex, region, city;
  final String street, house, birthPlace, personal;

  String get fullName => [first, father, grand, family].where((p) => p.isNotEmpty).join(' ');
  bool get deceased => death.isNotEmpty;
  bool get female => sex == 'أنثى';
  String get place => [region, city].where((p) => p.isNotEmpty).toSet().join(' — ');

  /// سنة من نص التاريخ (DD/MM/YYYY أو أي صيغة فيها أربعة أرقام).
  static int? yearOf(String d) {
    final m = RegExp(r'(\d{4})').allMatches(d).toList();
    return m.isEmpty ? null : int.parse(m.last.group(1)!);
  }

  /// العمر بالسنوات: حتى الوفاة للمتوفى، وحتى اليوم للحي.
  int? get age {
    final b = yearOf(birth);
    if (b == null) return null;
    final end = deceased ? yearOf(death) : DateTime.now().year;
    if (end == null) return null;
    final a = end - b;
    return a < 0 || a > 130 ? null : a;
  }
}

/// رقم الهوية يُعرض دائماً تسع خانات بأصفار بادئة، ولو خُزّن رقماً.
String pad9(String v) => RegExp(r'^\d{1,8}$').hasMatch(v) ? v.padLeft(9, '0') : v;

/// خانة التحقق في رقم الهوية الفلسطيني.
bool idChecksumOk(String id) {
  if (!RegExp(r'^\d{9}$').hasMatch(id)) return false;
  var sum = 0;
  for (var i = 0; i < 9; i++) {
    final v = int.parse(id[i]) * (i.isEven ? 1 : 2);
    sum += v > 9 ? v - 9 : v;
  }
  return sum % 10 == 0;
}

class SearchResult {
  const SearchResult(this.people, {required this.more, required this.reading, this.error});
  final List<Person> people;
  final bool more;
  final String reading;
  final String? error;
}

/// قريب في بطاقة الشخص: [label] كما يقرؤها المستخدم، و[group] لترتيب الأقسام.
class Relative {
  const Relative(this.label, this.group, this.person, {this.code = 0});
  final String label;
  final RelGroup group;
  final Person person;
  final int code;
}

enum RelGroup {
  parents('الوالدان'),
  spouses('الزوج / الزوجة'),
  children('الأبناء'),
  siblings('الإخوة'),
  extended('القرابة الممتدة');

  const RelGroup(this.label);
  final String label;
}

class PersonDetail {
  const PersonDetail(this.person, this.relatives);
  final Person person;
  final List<Relative> relatives;

  List<Relative> of(RelGroup g) => relatives.where((r) => r.group == g).toList();
}

class KinStep {
  const KinStep(this.person, this.role);
  final Person person;

  /// up: صعوداً من الأول، lca: السلف المشترك، down: نزولاً إلى الثاني.
  final String role;
}

class KinshipResult {
  const KinshipResult({
    required this.a,
    required this.b,
    this.same = false,
    this.spouse = false,
    this.blood = false,
    this.aIs = '',
    this.bIs = '',
    this.degree = 0,
    this.path = const [],
  });
  final Person a, b;
  final bool same, spouse, blood;
  final String aIs, bIs;
  final int degree;
  final List<KinStep> path;
}

class TreeNode {
  TreeNode(this.person, this.depth);
  final Person person;
  final int depth;
  final List<Person> spouses = [];
  final List<TreeNode> children = [];
}

class TreeResult {
  const TreeResult(this.root, this.count, this.truncated, this.focusId, this.path);
  final TreeNode root;
  final int count;
  final bool truncated;
  final String focusId;
  final List<String> path;
}

class Count {
  const Count(this.label, this.n);
  final String label;
  final int n;
}

class Stats {
  const Stats({
    required this.persons,
    required this.relations,
    required this.sex,
    required this.dead,
    required this.gov,
    required this.families,
    required this.ages,
    required this.decades,
  });
  final int persons, relations;
  final List<Count> sex, dead, gov, families, ages, decades;
}

class DeceasedFilter {
  const DeceasedFilter({this.family = '', this.region = '', this.fromYear, this.toYear, this.sex = ''});
  final String family, region, sex;
  final int? fromYear, toYear;
}

const _blank = "('','-','0')";
const _sel = 'SELECT * FROM persons';

/// قراءة فقط: القاعدة تُفتح `immutable` فلا أقفال ولا ملفات journal، وأسرع قراءة.
/// كل الدوال منقولة من `app.py` v5.2.0 بنفس المنطق والاستعلامات.
class RegistryRepository {
  RegistryRepository(this.db, {this.path = ''});

  factory RegistryRepository.open(String path) {
    final uri = Uri.file(path).replace(queryParameters: {'immutable': '1'}).toString();
    final db = sqlite3.open(uri, uri: true, mode: OpenMode.readOnly);
    db.execute('PRAGMA mmap_size=0');
    db.execute('PRAGMA cache_size=-16000');
    return RegistryRepository(db, path: path);
  }

  final Database db;
  final String path;

  void close() => db.close();

  bool _tableExists(String name) =>
      db.select('SELECT 1 FROM sqlite_master WHERE name=?', [name]).isNotEmpty;

  late final bool hasFts = _tableExists('persons_fts');
  late final bool hasExtended = _tableExists('ExtendedRelations');

  int count() => db.select('SELECT COUNT(*) n FROM persons').first['n'] as int;

  int fileSize() => path.isEmpty ? 0 : File(path).lengthSync();

  Person? person(String id) {
    final n = int.tryParse(latinDigits(id).trim());
    if (n == null) return null;
    final r = db.select('$_sel WHERE CI_ID_NUM IN (?, ?) LIMIT 1', [n, pad9('$n')]);
    return r.isEmpty ? null : Person.fromRow(r.first);
  }

  Map<int, Person> _many(Iterable<int> ids) {
    final out = <int, Person>{};
    final list = ids.toSet().toList();
    for (var k = 0; k < list.length; k += 400) {
      final chunk = list.sublist(k, (k + 400).clamp(0, list.length));
      for (final r in db.select(
          '$_sel WHERE CI_ID_NUM IN (SELECT CAST(value AS INTEGER) FROM json_each(?))',
          [jsonEncode(chunk)])) {
        out.putIfAbsent(r['CI_ID_NUM'] as int, () => Person.fromRow(r));
      }
    }
    return out;
  }

  // ── البحث ──────────────────────────────────────────────────────────

  static const _nameCols = ['CI_FIRST_N', 'CI_FATHER_N', 'CI_GRAND_N', 'CI_FAMILY_N'];
  static const _fieldNames = ['الاسم الأول', 'اسم الأب', 'اسم الجد', 'العائلة'];
  static const _interps = {
    1: [[0], [3]],
    2: [[0, 1], [0, 3]],
    3: [[0, 1, 3], [0, 1, 2]],
    4: [[0, 1, 2, 3]],
  };

  /// متغيّرات الكلمة كما في `_variants`: كراسي الهمزة، المركّبات، «ال» حذفاً وإضافةً.
  static List<String> variants(String raw) {
    final base = fold(raw);
    final vs = <String>[base];
    void add(String x) {
      if (x.isNotEmpty && !vs.contains(x) && vs.length < 6) vs.add(x);
    }

    if (base.contains('ئ')) add(base.replaceAll('ئ', 'ي'));
    if (base.contains('ؤ')) add(base.replaceAll('ؤ', 'و'));
    if (base.contains('ء')) add(base.replaceAll('ء', ''));
    for (final sv in spaceVariants(base)) {
      add(sv);
    }
    if (base.startsWith('ال') && base.length > 4) {
      add(base.substring(2));
    } else if (base.length >= 3 && !base.contains(' ') && !base.startsWith('ال')) {
      add('ال$base');
      add('ال $base');
    }
    return vs;
  }

  /// شرط بادئة بنطاق يستعمل فهرس العمود (`_pfx`).
  static (String, List<Object?>) _pfx(String col, List<String> vs) {
    final c = <String>[];
    final p = <Object?>[];
    for (final v in vs) {
      c.add('($col >= ? AND $col < ?)');
      p
        ..add(v)
        ..add('$v\uffff');
    }
    return ('(${c.join(' OR ')})', p);
  }

  /// الكلمات مع ضمّ المركّبات (`_smart_tokens`).
  static List<String> nameTokens(String q) {
    const prefix = {'عبد', 'ابو', 'ام', 'بن', 'ابن', 'ال', 'ابي', 'ذو'};
    final raw = q.replaceAll(RegExp(r'''[%_\\"'`()*:^{}\[\]+\-]'''), ' ');
    final t = raw.split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
    final out = <String>[];
    var i = 0;
    while (i < t.length) {
      if (i + 1 < t.length &&
          (prefix.contains(fold(t[i])) || compoundTail.contains(fold(t[i + 1])))) {
        out.add('${t[i]} ${t[i + 1]}');
        i += 2;
      } else {
        out.add(t[i]);
        i++;
      }
    }
    return out;
  }

  /// البحث الذكي من خانة واحدة (`h_smart_search`): رقم هوية، أو اسم بترتيبه المعتاد،
  /// وإلا الكلمات بأي ترتيب عبر FTS5. النتائج مرتّبة بدرجة المطابقة.
  SearchResult smartSearch(String text, {int limit = 100, String sex = '', String region = ''}) {
    final q = latinDigits(text).trim();
    if (q.isEmpty) return const SearchResult([], more: false, reading: '');
    final extra = <String>[];
    final extraP = <Object?>[];
    if (sex.isNotEmpty) {
      extra.add('CI_SEX_CD = ?');
      extraP.add(sex);
    }
    if (region.isNotEmpty) {
      extra.add('CITTTTY = ?');
      extraP.add(region);
    }
    final ex = extra.map((e) => ' AND $e').join();

    final digits = q.replaceAll(RegExp(r'\s'), '');
    if (RegExp(r'^\d+$').hasMatch(digits)) {
      if (digits.length < 5) {
        return const SearchResult([], more: false, reading: 'رقم هوية', error: 'رقم الهوية قصير جداً.');
      }
      final rows = db.select('$_sel WHERE CI_ID_NUM IN (?, ?)$ex LIMIT 2',
          [int.parse(digits), digits.padLeft(9, '0'), ...extraP]);
      return SearchResult(rows.map(Person.fromRow).toList(), more: false, reading: 'رقم هوية');
    }

    final tokens = nameTokens(q);
    if (tokens.isEmpty || tokens.fold<int>(0, (s, t) => s + fold(t).length) < 2) {
      return const SearchResult([], more: false, reading: '', error: 'اكتب حرفين على الأقل.');
    }
    final tf = tokens.map(fold).toList();
    final vars = tokens.map(variants).toList();
    final seen = <int>{};
    final out = <(Row, List<int>?)>[];
    var reading = '';
    final interps = _interps[tokens.length];
    if (interps != null) {
      for (final pos in interps) {
        final conds = <String>[];
        final params = <Object?>[];
        for (var i = 0; i < pos.length; i++) {
          final (c, p) = _pfx(_nameCols[pos[i]], vars[i]);
          conds.add(c);
          params.addAll(p);
        }
        final got = db.select('$_sel WHERE ${conds.join(' AND ')}$ex LIMIT ${limit + 1}',
            [...params, ...extraP]);
        for (final r in got) {
          if (seen.add(r['CI_ID_NUM'] as int)) out.add((r, pos));
        }
        if (reading.isEmpty && got.isNotEmpty) {
          reading = [for (var i = 0; i < pos.length; i++) '${_fieldNames[pos[i]]}: ${tokens[i]}']
              .join('، ');
        }
        // تفسير أعطى نتائج كافية يكفي (كما في الأصل)؛ رفع السقف لا يجرّ بقية التفسيرات.
        if (out.length > math.min(limit, 100)) break;
      }
    }
    if (out.isEmpty) {
      reading = 'الكلمات بأي ترتيب: ${tokens.join(' + ')}';
      final long = [for (var i = 0; i < tf.length; i++) if (tf[i].length >= 3) i];
      final short = [for (var i = 0; i < tf.length; i++) if (tf[i].length < 3) i];
      ResultSet? got;
      if (long.isNotEmpty && hasFts) {
        final parts = [
          for (final i in long)
            '(${vars[i].where((v) => v.length >= 3).map((v) => '"${v.replaceAll('"', ' ')}"').join(' OR ')})'
        ];
        try {
          got = db.select(
              'SELECT p.* FROM persons_fts JOIN persons p ON p.rowid = persons_fts.rowid '
              'WHERE persons_fts MATCH ?${extra.map((e) => ' AND p.$e').join()} LIMIT ${limit + 1}',
              [parts.join(' AND '), ...extraP]);
        } catch (_) {
          got = null;
        }
      }
      for (final r in got ?? const <Row>[]) {
        if (short.isNotEmpty) {
          final hay = _nameCols.map((c) => r[c]?.toString() ?? '').join(' ');
          if (!short.every((i) => hay.contains(tf[i]))) continue;
        }
        if (seen.add(r['CI_ID_NUM'] as int)) out.add((r, null));
      }
    }
    final more = out.length > limit;
    final page = out.take(limit).toList();
    final scored = [
      for (var n = 0; n < page.length; n++) (_score(page[n].$1, tokens, page[n].$2), n, page[n].$1)
    ]..sort((a, b) => a.$1 != b.$1 ? b.$1.compareTo(a.$1) : a.$2.compareTo(b.$2));
    return SearchResult(scored.map((s) => Person.fromRow(s.$3)).toList(),
        more: more, reading: reading);
  }

  static double _score(Row r, List<String> tokens, List<int>? pos) {
    final cols = ['CI_FIRST_ARB', 'CI_FATHER_ARB', 'CI_GRAND_FATHER_ARB', 'CI_FAMILY_ARB']
        .map((c) => skey(r[c]?.toString() ?? ''))
        .toList();
    var s = 0.0;
    for (var i = 0; i < tokens.length; i++) {
      final t = skey(tokens[i]);
      var best = 0;
      for (var j = 0; j < cols.length; j++) {
        final exact = pos != null && i < pos.length && pos[i] == j ? 4 : 3;
        if (cols[j] == t) {
          if (exact > best) best = exact;
        } else if (cols[j].startsWith(t)) {
          if (2 > best) best = 2;
        } else if (t.isNotEmpty && cols[j].contains(t)) {
          if (1 > best) best = 1;
        }
      }
      s += best;
    }
    if (isBlankField(r['CI_DEAD_DT']?.toString())) s += 0.5;
    return s;
  }

  /// البحث المتقدّم بالحقول (`h_search`): مرن = بالأسماء المطبّعة وصيغها، موسّع = يحتوي.
  SearchResult fieldSearch(Map<String, String> f,
      {bool flex = true, bool contains = false, int limit = 100}) {
    String v(String k) => latinDigits(f[k] ?? '').trim();
    const nameKeys = {
      'first': ('CI_FIRST_ARB', 'CI_FIRST_N'),
      'father': ('CI_FATHER_ARB', 'CI_FATHER_N'),
      'grand': ('CI_GRAND_FATHER_ARB', 'CI_GRAND_N'),
      'family': ('CI_FAMILY_ARB', 'CI_FAMILY_N'),
      'mother': ('MOTHER_NAME1', 'MOTHER_N'),
    };
    final filledNames = nameKeys.keys.where((k) => v(k).isNotEmpty).toList();
    final others = ['ssn', 'gender', 'region', 'birth'].where((k) => v(k).isNotEmpty).toList();
    // الحالة: alive = على قيد الحياة، dead = متوفى (عمود CI_DEAD_DT مفهرس).
    final status = v('status');

    // المسار السريع: حقل اسم واحد + بحث موسّع ← FTS5 بدل LIKE '%..%'.
    if (status.isEmpty &&
        contains &&
        filledNames.length == 1 &&
        others.isEmpty &&
        hasFts &&
        fold(v(filledNames.first)).length >= 3) {
      final col = nameKeys[filledNames.first]!.$2;
      final needle = fold(v(filledNames.first)).replaceAll('"', ' ');
      final rows = db.select(
          'SELECT p.* FROM persons_fts JOIN persons p ON p.rowid = persons_fts.rowid '
          'WHERE persons_fts MATCH ? LIMIT ${limit + 1}',
          ['$col : "$needle"']);
      return SearchResult(rows.take(limit).map(Person.fromRow).toList(),
          more: rows.length > limit, reading: 'يحتوي');
    }

    final conds = <String>[];
    final params = <Object?>[];
    var nameFields = 0;
    final ssn = v('ssn').replaceAll(RegExp(r'\D'), '');
    if (ssn.isNotEmpty) {
      conds.add('CI_ID_NUM IN (?, ?)');
      params
        ..add(int.parse(ssn))
        ..add(ssn.padLeft(9, '0'));
    }
    for (final k in filledNames) {
      final (raw, norm) = nameKeys[k]!;
      final col = flex ? norm : raw;
      final needle = flex ? fold(v(k)) : v(k);
      final vs = flex ? spaceVariants(needle) : [needle];
      if (contains) {
        conds.add('(${List.filled(vs.length, '$col LIKE ?').join(' OR ')})');
        params.addAll(vs.map((x) => '%$x%'));
      } else {
        final (c, p) = _pfx(col, vs);
        conds.add(c);
        params.addAll(p);
      }
      if (v(k).length >= 2) nameFields++;
    }
    for (final (k, col) in [('gender', 'CI_SEX_CD'), ('region', 'CITTTTY'), ('birth', 'CI_BIRTH_DT')]) {
      if (v(k).isNotEmpty) {
        conds.add('$col = ?');
        params.add(v(k));
      }
    }
    if (status == 'dead') {
      conds.add("CI_DEAD_DT > '0'");
    } else if (status == 'alive') {
      conds.add('(CI_DEAD_DT IN $_blank OR CI_DEAD_DT IS NULL)');
    }
    if (conds.isEmpty) {
      return const SearchResult([], more: false, reading: '', error: 'أدخل معياراً واحداً على الأقل للبحث.');
    }
    final filled = filledNames.length + others.length;
    // المتوفون وحدهم مسموح (فهرس الوفاة يجعلها فورية)؛ الأحياء وحدهم واسعة جداً.
    if (!(ssn.isNotEmpty || v('birth').isNotEmpty || nameFields >= 1 || filled >= 2 || status == 'dead')) {
      return const SearchResult([], more: false, reading: '',
          error: 'معايير البحث واسعة جداً — أضف اسماً أو رقم هوية.');
    }
    final rows = db.select('$_sel WHERE ${conds.join(' AND ')} LIMIT ${limit + 1}', params);
    return SearchResult(rows.take(limit).map(Person.fromRow).toList(),
        more: rows.length > limit, reading: status == 'dead' ? 'المتوفون' : 'بحث متقدّم');
  }

  /// حالة القاعدة لصفحة الإعدادات: العلاقات والأكواد ومكوّنات التجهيز الفعلية.
  Map<String, Object?> health() {
    final hasRel = _tableExists('Relations');
    final cols = {for (final r in db.select('PRAGMA table_info(persons)')) r['name'] as String};
    return {
      'relations': hasRel ? db.select('SELECT COUNT(*) n FROM Relations').first['n'] as int : 0,
      'codes': hasRel ? db.select('SELECT COUNT(DISTINCT CF_RELATIVE_CD) n FROM Relations').first['n'] as int : 0,
      'normalized': cols.contains('CI_FIRST_N'),
      'fts': hasFts,
      'extended': hasExtended,
    };
  }

  /// المحافظات الموجودة فعلاً، لقائمة الاختيار.
  List<String> regions() => [
        for (final r in db.select(
            'SELECT DISTINCT CITTTTY v FROM persons WHERE CITTTTY NOT IN $_blank ORDER BY CITTTTY'))
          r['v'].toString()
      ];

  // ── بطاقة الشخص ────────────────────────────────────────────────────

  /// `:id` معامل واحد مسمّى يتكرّر في الاستعلام، فيُربط بقيمة واحدة.
  static const _relSql = '''
WITH fp(par) AS (SELECT DISTINCT CF_ID_RELATIVE FROM Relations WHERE CF_ID_NUM = :id AND CF_RELATIVE_CD IN (1,11)),
mp(par) AS (SELECT DISTINCT CF_ID_RELATIVE FROM Relations WHERE CF_ID_NUM = :id AND CF_RELATIVE_CD IN (2,12)),
fs(sid, scd) AS (SELECT d.CF_ID_NUM, d.CF_RELATIVE_CD FROM fp JOIN Relations d ON d.CF_ID_RELATIVE = fp.par
  WHERE d.CF_RELATIVE_CD IN (1,2,11,12) AND d.CF_ID_NUM <> :id),
ms(sid, scd) AS (SELECT d.CF_ID_NUM, d.CF_RELATIVE_CD FROM mp JOIN Relations d ON d.CF_ID_RELATIVE = mp.par
  WHERE d.CF_RELATIVE_CD IN (1,2,11,12) AND d.CF_ID_NUM <> :id
  AND NOT EXISTS (SELECT 1 FROM fs WHERE fs.sid = d.CF_ID_NUM))
SELECT d.CF_ID_RELATIVE rid, d.CF_RELATIVE_CD rcd, 1 flag, NULL shm FROM Relations d WHERE d.CF_ID_NUM = :id
UNION ALL
SELECT sid, scd, 2, EXISTS (SELECT 1 FROM Relations a JOIN Relations b ON a.CF_ID_RELATIVE = b.CF_ID_RELATIVE
  WHERE a.CF_ID_NUM = :id AND b.CF_ID_NUM = fs.sid AND a.CF_RELATIVE_CD IN (2,12) AND b.CF_RELATIVE_CD IN (2,12))
FROM fs
UNION ALL
SELECT sid, scd, 3, 1 FROM ms
UNION ALL
SELECT CF_ID_NUM, CF_RELATIVE_CD, 4, NULL FROM Relations WHERE CF_ID_RELATIVE = :id AND CF_RELATIVE_CD IN (1,11,2,12)
''';

  PersonDetail? detail(String id) {
    final p = person(id);
    if (p == null) return null;
    final pid = int.parse(p.id);
    final rows = db.select(_relSql, [pid]);
    final ids = rows.map((r) => r['rid'] as int).toSet();
    final ext = hasExtended
        ? db.select(
            "SELECT er.relative_id rid, er.relation_type code, COALESCE(l.label_ar, '') label "
            'FROM ExtendedRelations er LEFT JOIN ExtendedRelationLegend l ON l.code = er.relation_type '
            'WHERE er.person_id = ? ORDER BY er.relation_type',
            [pid])
        : null;
    if (ext != null) ids.addAll(ext.map((r) => r['rid'] as int));
    final people = _many(ids);
    final out = <Relative>[];
    final seen = <String>{};
    for (final r in rows) {
      final q = people[r['rid'] as int];
      if (q == null) continue;
      final cd = r['rcd'] as int;
      final flag = r['flag'] as int;
      final (label, group) = switch (flag) {
        1 when cd == 4 => (q.female ? 'زوجة' : 'زوج', RelGroup.spouses),
        1 when cd == 1 || cd == 11 => ('الأب', RelGroup.parents),
        1 when cd == 2 || cd == 12 => ('الأم', RelGroup.parents),
        1 => (q.female ? 'ابنة' : 'ابن', RelGroup.children),
        2 => (
            r['shm'] == 1 ? (q.female ? 'شقيقة' : 'شقيق') : (q.female ? 'أخت لأب' : 'أخ لأب'),
            RelGroup.siblings
          ),
        3 => (q.female ? 'أخت لأم' : 'أخ لأم', RelGroup.siblings),
        _ => (q.female ? 'ابنة' : 'ابن', RelGroup.children),
      };
      if (seen.add('${group.index}:${q.id}')) out.add(Relative(label, group, q, code: cd));
    }
    for (final r in ext ?? const <Row>[]) {
      final q = people[r['rid'] as int];
      if (q != null && seen.add('x:${q.id}:${r['code']}')) {
        out.add(Relative(r['label'] as String, RelGroup.extended, q, code: r['code'] as int));
      }
    }
    int byBirth(Relative a, Relative b) =>
        (Person.yearOf(a.person.birth) ?? 9999).compareTo(Person.yearOf(b.person.birth) ?? 9999);
    final sorted = <Relative>[];
    for (final g in RelGroup.values) {
      final part = out.where((r) => r.group == g).toList();
      if (g == RelGroup.children || g == RelGroup.siblings) part.sort(byBirth);
      sorted.addAll(part);
    }
    return PersonDetail(p, sorted);
  }

  // ── القرابة بين شخصين (`h_kinship`) ────────────────────────────────

  static const _ord = ['', 'الأول', 'الثاني', 'الثالث', 'الرابع', 'الخامس', 'السادس', 'السابع',
    'الثامن', 'التاسع', 'العاشر', 'الحادي عشر', 'الثاني عشر', 'الثالث عشر'];
  static String _o(int n) => n > 0 && n < _ord.length ? _ord[n] : '$n';

  Map<int, (int, int?)> _ancestry(int pid, [int maxGen = 12]) {
    final anc = <int, (int, int?)>{pid: (0, null)};
    var frontier = [pid];
    for (var g = 1; g <= maxGen && frontier.isNotEmpty; g++) {
      final rows = db.select(
          'SELECT CF_ID_NUM c, CF_ID_RELATIVE p FROM Relations WHERE CF_ID_NUM IN '
          '(SELECT CAST(value AS INTEGER) FROM json_each(?)) AND CF_RELATIVE_CD IN (1,11,2,12)',
          [jsonEncode(frontier)]);
      final nxt = <int>[];
      for (final r in rows) {
        final p = r['p'] as int;
        if (!anc.containsKey(p)) {
          anc[p] = (g, r['c'] as int);
          nxt.add(p);
        }
      }
      frontier = nxt;
    }
    return anc;
  }

  static List<int> _chain(Map<int, (int, int?)> anc, int top) {
    final c = [top];
    var cur = top;
    while (anc[cur]!.$2 != null) {
      cur = anc[cur]!.$2!;
      c.add(cur);
    }
    return c.reversed.toList();
  }

  static String _ancNoun(int g, bool f) => g == 1
      ? (f ? 'أم' : 'أب')
      : g == 2
          ? (f ? 'جدة' : 'جد')
          : '${f ? 'جدة' : 'جد'} (الجيل ${_o(g)})';
  static String _descNoun(int g, bool f) => g == 1
      ? (f ? 'ابنة' : 'ابن')
      : g == 2
          ? (f ? 'حفيدة' : 'حفيد')
          : '${f ? 'حفيدة' : 'حفيد'} (الجيل ${_o(g)})';
  static String _uncle(bool xf, bool af) => af ? (xf ? 'خالة' : 'خال') : (xf ? 'عمة' : 'عم');

  static String _term(List<int> nx, List<int> ny, Map<int, Person> pp, String? sib, [bool top = true]) {
    final da = nx.length - 1, dbb = ny.length - 1;
    bool fem(int i) => pp[i]?.female ?? false;
    final xf = fem(nx[0]);
    if (da == 0) return _ancNoun(dbb, xf);
    if (dbb == 0) return _descNoun(da, xf);
    if (da >= 2) return '${xf ? 'ابنة' : 'ابن'} ${_term(nx.sublist(1), ny, pp, sib, false)}';
    if (dbb == 1) {
      if (top) {
        if (sib == 'full') return xf ? 'شقيقة' : 'شقيق';
        if (sib == 'father') return xf ? 'أخت لأب' : 'أخ لأب';
        if (sib == 'mother') return xf ? 'أخت لأم' : 'أخ لأم';
      }
      return xf ? 'أخت' : 'أخ';
    }
    if (dbb == 2) return _uncle(xf, fem(ny[1]));
    if (dbb == 3) return '${_uncle(xf, fem(ny[2]))}${fem(ny[1]) ? ' الأم' : ' الأب'}';
    return '${_uncle(xf, fem(ny[dbb - 1]))} من الدرجة ${_o(dbb - 1)}';
  }

  KinshipResult? kinship(String aId, String bId) {
    final pa = person(aId), pb = person(bId);
    if (pa == null || pb == null) return null;
    final a = int.parse(pa.id), b = int.parse(pb.id);
    if (a == b) return KinshipResult(a: pa, b: pb, same: true);
    final spouse = db.select(
        'SELECT 1 FROM Relations WHERE CF_RELATIVE_CD=4 AND ((CF_ID_NUM=? AND CF_ID_RELATIVE=?) '
        'OR (CF_ID_NUM=? AND CF_ID_RELATIVE=?)) LIMIT 1',
        [a, b, b, a]).isNotEmpty;
    final ancA = _ancestry(a), ancB = _ancestry(b);
    final common = ancA.keys.where(ancB.containsKey).toList();
    if (common.isEmpty) return KinshipResult(a: pa, b: pb, spouse: spouse);
    final best = common.map((x) => ancA[x]!.$1 + ancB[x]!.$1).reduce((x, y) => x < y ? x : y);
    final lcas = common.where((x) => ancA[x]!.$1 + ancB[x]!.$1 == best).toList();
    final top = lcas.first;
    final nx = _chain(ancA, top), ny = _chain(ancB, top);
    final pp = _many({...nx, ...ny, ...lcas});
    String? sib;
    if (nx.length == 2 && ny.length == 2) {
      final fem = lcas.map((x) => pp[x]?.female ?? false).toList();
      if (lcas.length >= 2 && fem.contains(true) && fem.contains(false)) {
        sib = 'full';
      } else if (!fem.first) {
        sib = 'father';
      } else {
        sib = 'mother';
      }
    }
    final path = <KinStep>[
      for (final x in nx)
        if (pp[x] != null) KinStep(pp[x]!, x == top ? 'lca' : 'up'),
      for (final x in ny.sublist(0, ny.length - 1).reversed)
        if (pp[x] != null) KinStep(pp[x]!, 'down'),
    ];
    return KinshipResult(
      a: pa,
      b: pb,
      spouse: spouse,
      blood: true,
      aIs: _term(nx, ny, pp, sib),
      bIs: _term(ny, nx, pp, sib),
      degree: best,
      path: path,
    );
  }

  // ── الشجرة (`_build_tree`) ─────────────────────────────────────────

  List<int> _ancestorChain(int pid, [int maxd = 40]) {
    final rows = db.select('''
WITH RECURSIVE up(id, d) AS (SELECT ?, 0 UNION ALL
  SELECT (SELECT r.CF_ID_RELATIVE FROM Relations r WHERE r.CF_ID_NUM = up.id AND r.CF_RELATIVE_CD IN (1,11) LIMIT 1), up.d + 1
  FROM up WHERE up.id IS NOT NULL AND up.d < ?)
SELECT id FROM up WHERE id IS NOT NULL ORDER BY d''', [pid, maxd]);
    final chain = <int>[];
    for (final r in rows) {
      final i = r['id'] as int;
      if (chain.contains(i)) break;
      chain.add(i);
    }
    final have = _many(chain);
    final c = chain.where(have.containsKey).toList();
    return c.isEmpty ? [pid] : c;
  }

  TreeResult? tree(String id, {bool fromTop = true, int maxDepth = 7, int maxNodes = 1200}) {
    final p = person(id);
    if (p == null) return null;
    final pid = int.parse(p.id);
    var chain = [pid];
    var depthCap = maxDepth;
    if (fromTop) {
      chain = _ancestorChain(pid);
      depthCap = (maxDepth > chain.length + 1 ? maxDepth : chain.length + 1).clamp(1, 45);
    }
    final root = chain.last;
    final path = chain.toSet();
    final persons = <int, Person>{};
    final kids = <int, List<int>>{};
    final spouses = <int, List<int>>{};
    var frontier = [root];
    final seenF = {root};
    persons.addAll(_many(frontier));
    for (var d = 0; frontier.isNotEmpty; d++) {
      final js = jsonEncode(frontier);
      for (final r in db.select(
          'SELECT DISTINCT CF_ID_RELATIVE par, CF_ID_NUM ch FROM Relations WHERE CF_ID_RELATIVE IN '
          '(SELECT CAST(value AS INTEGER) FROM json_each(?)) AND CF_RELATIVE_CD IN (1,11,2,12)',
          [js])) {
        kids.putIfAbsent(r['par'] as int, () => []).add(r['ch'] as int);
      }
      for (final r in db.select(
          'SELECT DISTINCT CF_ID_NUM me, CF_ID_RELATIVE sp FROM Relations WHERE CF_ID_NUM IN '
          '(SELECT CAST(value AS INTEGER) FROM json_each(?)) AND CF_RELATIVE_CD = 4',
          [js])) {
        spouses.putIfAbsent(r['me'] as int, () => []).add(r['sp'] as int);
      }
      if (d >= depthCap || persons.length >= maxNodes * 2 + 50) break;
      final nxt = <int>[];
      for (final i in frontier) {
        for (final c in kids[i] ?? const <int>[]) {
          if (seenF.add(c)) nxt.add(c);
        }
      }
      persons.addAll(_many([...nxt, for (final i in frontier) ...?spouses[i]]));
      frontier = nxt;
    }
    final seen = <int>{};
    var count = 0;
    var truncated = false;
    TreeNode? build(int i, int depth) {
      if (seen.contains(i) || (count >= maxNodes && !path.contains(i))) {
        if (!seen.contains(i)) truncated = true;
        return null;
      }
      final pp = persons[i];
      if (pp == null) return null;
      seen.add(i);
      count++;
      final node = TreeNode(pp, depth);
      for (final s in spouses[i] ?? const <int>[]) {
        final sp = persons[s];
        if (sp != null && !node.spouses.any((x) => x.id == sp.id)) node.spouses.add(sp);
      }
      final ks = (kids[i] ?? const <int>[]).toSet().toList()
        ..sort((a, b) => (Person.yearOf(persons[a]?.birth ?? '') ?? 9999)
            .compareTo(Person.yearOf(persons[b]?.birth ?? '') ?? 9999));
      if (depth < depthCap) {
        for (final c in ks) {
          final cn = build(c, depth + 1);
          if (cn != null) node.children.add(cn);
        }
      } else if (ks.isNotEmpty) {
        truncated = true;
      }
      return node;
    }

    final r = build(root, 0);
    if (r == null) return null;
    return TreeResult(r, count, truncated, p.id,
        [for (final i in chain.reversed) if (persons[i] != null) persons[i]!.id]);
  }

  // ── المتوفون ───────────────────────────────────────────────────────

  (String, List<Object?>) _deadWhere(DeceasedFilter f) {
    final c = <String>["CI_DEAD_DT > '0'"];
    final p = <Object?>[];
    if (f.family.trim().isNotEmpty) {
      final (s, pp) = _pfx('CI_FAMILY_N', variants(f.family.trim()));
      c.add(s);
      p.addAll(pp);
    }
    if (f.region.isNotEmpty) {
      c.add('CITTTTY = ?');
      p.add(f.region);
    }
    if (f.sex.isNotEmpty) {
      c.add('CI_SEX_CD = ?');
      p.add(f.sex);
    }
    const y = 'CAST(substr(CI_DEAD_DT, -4) AS INTEGER)';
    if (f.fromYear != null) {
      c.add('$y >= ?');
      p.add(f.fromYear);
    }
    if (f.toYear != null) {
      c.add('$y <= ?');
      p.add(f.toYear);
    }
    return (c.join(' AND '), p);
  }

  int deceasedCount(DeceasedFilter f) {
    final (w, p) = _deadWhere(f);
    return db.select('SELECT COUNT(*) n FROM persons WHERE $w', p).first['n'] as int;
  }

  List<Person> deceased(DeceasedFilter f, {int offset = 0, int limit = 100}) {
    final (w, p) = _deadWhere(f);
    return db
        .select('$_sel WHERE $w ORDER BY CI_ID_NUM LIMIT ? OFFSET ?', [...p, limit, offset])
        .map(Person.fromRow)
        .toList();
  }

  /// يكتب المتوفين مباشرة إلى ملف CSV (بلا تحميل الكل في الذاكرة). [max] صفر = الكل.
  int exportDeceasedCsv(DeceasedFilter f, String outPath, {int max = 0}) {
    final (w, p) = _deadWhere(f);
    final sink = File(outPath).openSync(mode: FileMode.write);
    try {
      sink.writeStringSync('\uFEFF${csvHeader.join(',')}\r\n');
      final st = db.prepare('$_sel WHERE $w ORDER BY CI_ID_NUM${max > 0 ? ' LIMIT $max' : ''}');
      var n = 0;
      final cur = st.selectCursor(p);
      while (cur.moveNext()) {
        sink.writeStringSync('${csvRow(Person.fromRow(cur.current))}\r\n');
        n++;
      }
      st.close();
      return n;
    } finally {
      sink.closeSync();
    }
  }

  static const csvHeader = ['رقم الهوية', 'الاسم الأول', 'اسم الأب', 'اسم الجد', 'العائلة',
    'اسم الأم', 'الجنس', 'تاريخ الميلاد', 'تاريخ الوفاة', 'العمر', 'المحافظة', 'المدينة'];

  static String csvRow(Person p) {
    String e(String v) => v.contains(RegExp(r'[",\r\n]')) ? '"${v.replaceAll('"', '""')}"' : v;
    return [p.id, p.first, p.father, p.grand, p.family, p.mother, p.sex, p.birth, p.death,
      p.age?.toString() ?? '', p.region, p.city].map(e).join(',');
  }

  // ── الإحصاءات (`_build_stats` + `_build_stats_advanced`) ───────────

  Stats stats() {
    List<Count> pairs(String sql, [List<Object?> p = const []]) => [
          for (final r in db.select(sql, p))
            Count('${r.columnAt(0) ?? 'غير محدد'}', r.columnAt(1) as int)
        ];
    final year = DateTime.now().year;
    const birthOk = "length(CI_BIRTH_DT)>=10 AND substr(CI_BIRTH_DT,7,4) GLOB '[0-9][0-9][0-9][0-9]'";
    return Stats(
      persons: count(),
      relations: db.select('SELECT COUNT(*) n FROM Relations').first['n'] as int,
      sex: pairs('SELECT CI_SEX_CD, COUNT(*) FROM persons GROUP BY CI_SEX_CD ORDER BY 2 DESC'),
      dead: pairs("SELECT CASE WHEN CI_DEAD_DT NOT IN $_blank THEN 'متوفى' ELSE 'على قيد الحياة' END s, "
          'COUNT(*) FROM persons GROUP BY s ORDER BY 2 DESC'),
      gov: pairs('SELECT CITTTTY, COUNT(*) FROM persons WHERE CITTTTY NOT IN $_blank '
          'GROUP BY CITTTTY ORDER BY 2 DESC LIMIT 15'),
      families: pairs('SELECT CI_FAMILY_ARB, COUNT(*) FROM persons WHERE CI_FAMILY_ARB NOT IN $_blank '
          'GROUP BY CI_FAMILY_ARB ORDER BY 2 DESC LIMIT 15'),
      ages: pairs(
          'WITH a AS (SELECT (? - CAST(substr(CI_BIRTH_DT,7,4) AS INTEGER)) age FROM persons WHERE $birthOk) '
          "SELECT CASE WHEN age<5 THEN 'أقل من 5' WHEN age<15 THEN '5 - 14' WHEN age<25 THEN '15 - 24' "
          "WHEN age<40 THEN '25 - 39' WHEN age<60 THEN '40 - 59' ELSE '60 فأكثر' END grp, COUNT(*) "
          'FROM a WHERE age>=0 AND age<=120 GROUP BY grp ORDER BY MIN(age)',
          [year]),
      decades: pairs(
          "SELECT ((CAST(substr(CI_BIRTH_DT,7,4) AS INTEGER)/10)*10)||'s' d, COUNT(*) FROM persons "
          'WHERE $birthOk AND CAST(substr(CI_BIRTH_DT,7,4) AS INTEGER) BETWEEN 1900 AND 2030 '
          'GROUP BY d ORDER BY d'),
    );
  }

  // ── الجودة (`_quality_steps`) ──────────────────────────────────────

  /// نتيجة الفحص بنفس مفاتيح `_quality_steps` في app.py (تُحفظ JSON كما هي).
  Map<String, Object?> quality() {
    int one(String sql) => db.select(sql).first.columnAt(0) as int? ?? 0;
    final par = db.select(
        'WITH f AS (SELECT DISTINCT CF_ID_NUM id FROM Relations WHERE CF_RELATIVE_CD IN (1,11)), '
        'm AS (SELECT DISTINCT CF_ID_NUM id FROM Relations WHERE CF_RELATIVE_CD IN (2,12)) '
        'SELECT SUM(CASE WHEN f.id IS NOT NULL AND m.id IS NOT NULL THEN 1 ELSE 0 END) both_p, '
        'SUM(CASE WHEN f.id IS NOT NULL AND m.id IS NULL THEN 1 ELSE 0 END) father_only, '
        'SUM(CASE WHEN f.id IS NULL AND m.id IS NOT NULL THEN 1 ELSE 0 END) mother_only, '
        'SUM(CASE WHEN f.id IS NULL AND m.id IS NULL THEN 1 ELSE 0 END) neither '
        'FROM persons p LEFT JOIN f ON f.id=p.CI_ID_NUM LEFT JOIN m ON m.id=p.CI_ID_NUM').first;
    final fld = db.select('SELECT '
        'SUM(CASE WHEN CI_BIRTH_DT IS NULL OR CI_BIRTH_DT IN $_blank THEN 1 ELSE 0 END) no_birth, '
        'SUM(CASE WHEN MOTHER_NAME1 IS NULL OR MOTHER_NAME1 IN $_blank THEN 1 ELSE 0 END) no_mother, '
        'SUM(CASE WHEN CITTTTY IS NULL OR CITTTTY IN $_blank THEN 1 ELSE 0 END) no_region, '
        'SUM(CASE WHEN CI_SEX_CD IS NULL OR CI_SEX_CD IN $_blank THEN 1 ELSE 0 END) no_sex, '
        'SUM(CASE WHEN CI_FAMILY_ARB IS NULL OR CI_FAMILY_ARB IN $_blank THEN 1 ELSE 0 END) no_family, '
        'SUM(CASE WHEN CI_DEAD_DT IS NOT NULL AND CI_DEAD_DT NOT IN $_blank THEN 1 ELSE 0 END) dead '
        'FROM persons').first;
    var badCheck = 0;
    final st = db.prepare('SELECT CI_ID_NUM FROM persons');
    final cur = st.selectCursor();
    while (cur.moveNext()) {
      if (!idChecksumOk(pad9('${cur.current.columnAt(0)}'))) badCheck++;
    }
    st.close();
    Map<String, int> m(Row r) => {for (final k in r.keys) k: (r[k] as int?) ?? 0};
    return {
      'persons': count(),
      'relations': one('SELECT COUNT(*) FROM Relations'),
      'orphan_subject': one('SELECT COUNT(*) FROM Relations r LEFT JOIN persons p ON p.CI_ID_NUM=r.CF_ID_NUM '
          'WHERE p.CI_ID_NUM IS NULL'),
      'orphan_target': one('SELECT COUNT(*) FROM Relations r LEFT JOIN persons p ON p.CI_ID_NUM=r.CF_ID_RELATIVE '
          'WHERE p.CI_ID_NUM IS NULL'),
      'isolated': one('SELECT COUNT(*) FROM persons p WHERE '
          'NOT EXISTS (SELECT 1 FROM Relations r WHERE r.CF_ID_NUM=p.CI_ID_NUM) AND '
          'NOT EXISTS (SELECT 1 FROM Relations r WHERE r.CF_ID_RELATIVE=p.CI_ID_NUM)'),
      'parents': m(par),
      'fields': m(fld),
      'dup_ids': one('SELECT COUNT(*) FROM (SELECT CI_ID_NUM FROM persons GROUP BY CI_ID_NUM HAVING COUNT(*)>1)'),
      'empty_ids': one("SELECT COUNT(*) FROM persons WHERE CI_ID_NUM IS NULL OR CI_ID_NUM=''"),
      'bad_check': badCheck,
      'codes': [
        for (final r in db.select(
            'SELECT CF_RELATIVE_CD c, COUNT(*) n FROM Relations GROUP BY CF_RELATIVE_CD ORDER BY n DESC'))
          [r['c'], r['n']]
      ],
      'at': DateTime.now().millisecondsSinceEpoch,
    };
  }

  /// مؤشّر الجودة من 100 (`qualityScore` في index.html حرفياً).
  static int qualityScore(Map<String, Object?> r) {
    int g(String k) => (r[k] as num?)?.toInt() ?? 0;
    int sub(String o, String k) => ((r[o] as Map?)?[k] as num?)?.toInt() ?? 0;
    final pp = g('persons') < 1 ? 1 : g('persons');
    final rr = g('relations') < 1 ? 1 : g('relations');
    double rate(int n, int t) => (n / t).clamp(0.0, 1.0);
    double cap(double x) => x > 1 ? 1 : x;
    final pen = .25 * cap(rate(g('orphan_subject') + g('orphan_target'), rr) * 8) +
        .15 * cap(rate(g('isolated'), pp) * 4) +
        .10 * rate(sub('parents', 'neither'), pp) +
        .15 * rate(sub('fields', 'no_birth'), pp) +
        .10 * rate(sub('fields', 'no_mother'), pp) +
        .10 * rate(sub('fields', 'no_region'), pp) +
        .05 * rate(sub('fields', 'no_sex'), pp) +
        .10 * cap(rate(g('dup_ids') + g('empty_ids'), pp) * 50);
    return (100 * (1 - pen)).round().clamp(0, 100);
  }

  static const _kinds = {
    'isolated': 'NOT EXISTS (SELECT 1 FROM Relations r WHERE r.CF_ID_NUM=p.CI_ID_NUM) AND '
        'NOT EXISTS (SELECT 1 FROM Relations r WHERE r.CF_ID_RELATIVE=p.CI_ID_NUM)',
    'no_parents':
        'NOT EXISTS (SELECT 1 FROM Relations r WHERE r.CF_ID_NUM=p.CI_ID_NUM AND r.CF_RELATIVE_CD IN (1,11,2,12))',
    'no_birth': '(p.CI_BIRTH_DT IS NULL OR p.CI_BIRTH_DT IN $_blank)',
    'no_mother': '(p.MOTHER_NAME1 IS NULL OR p.MOTHER_NAME1 IN $_blank)',
    'no_region': '(p.CITTTTY IS NULL OR p.CITTTTY IN $_blank)',
    'no_sex': '(p.CI_SEX_CD IS NULL OR p.CI_SEX_CD IN $_blank)',
    'no_family': '(p.CI_FAMILY_ARB IS NULL OR p.CI_FAMILY_ARB IN $_blank)',
    'dup_ids': 'p.CI_ID_NUM IN (SELECT CI_ID_NUM FROM persons GROUP BY CI_ID_NUM HAVING COUNT(*)>1)',
    'empty_ids': "(p.CI_ID_NUM IS NULL OR p.CI_ID_NUM='')",
    'dead': '(p.CI_DEAD_DT IS NOT NULL AND p.CI_DEAD_DT NOT IN $_blank)',
  };

  /// سجلات حالة جودة واحدة، بالترقيم.
  List<Person> qualitySample(String kind, {int offset = 0, int limit = 100}) {
    if (kind == 'bad_check') {
      final out = <Person>[];
      var skipped = 0;
      final st = db.prepare('SELECT * FROM persons p ORDER BY rowid');
      final cur = st.selectCursor();
      while (cur.moveNext() && out.length < limit) {
        final p = Person.fromRow(cur.current);
        if (idChecksumOk(p.id)) continue;
        if (skipped++ < offset) continue;
        out.add(p);
      }
      st.close();
      return out;
    }
    final w = _kinds[kind];
    if (w == null) return const [];
    return db
        .select('SELECT * FROM persons p WHERE $w ORDER BY p.rowid LIMIT ? OFFSET ?', [limit, offset])
        .map(Person.fromRow)
        .toList();
  }
}
