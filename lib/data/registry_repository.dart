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
    required this.city,
  });

  factory Person.fromRow(Row r) {
    String s(String k) {
      final v = r.containsKey(k) ? r[k] : null;
      final t = v?.toString().trim() ?? '';
      return isBlankField(t) ? '' : t;
    }

    return Person(
      id: _pad9(s('CI_ID_NUM')),
      first: s('CI_FIRST_ARB'),
      father: s('CI_FATHER_ARB'),
      grand: s('CI_GRAND_FATHER_ARB'),
      family: s('CI_FAMILY_ARB'),
      mother: s('MOTHER_NAME1'),
      birth: s('CI_BIRTH_DT'),
      death: s('CI_DEAD_DT'),
      sex: s('CI_SEX_CD'),
      city: s('CITY').isNotEmpty ? s('CITY') : s('CITTTTY'),
    );
  }

  final String id, first, father, grand, family, mother, birth, death, sex, city;

  String get fullName =>
      [first, father, grand, family].where((p) => p.isNotEmpty).join(' ');
  bool get deceased => death.isNotEmpty;
  bool get female => sex == 'أنثى';
}

/// رقم الهوية يُعرض دائماً تسع خانات بأصفار بادئة، ولو خُزّن رقماً.
String _pad9(String v) => RegExp(r'^\d{1,8}$').hasMatch(v) ? v.padLeft(9, '0') : v;

class SearchResult {
  const SearchResult(this.people, {required this.more, required this.reading});
  final List<Person> people;

  /// يوجد أكثر مما عُرض — زِد كلمة للتضييق.
  final bool more;
  final String reading;
}

/// قراءة فقط: القاعدة تُفتح `immutable` فلا أقفال ولا ملفات journal، وأسرع قراءة.
class RegistryRepository {
  RegistryRepository(this.db);

  factory RegistryRepository.open(String path) {
    final uri = Uri.file(path).replace(queryParameters: {'immutable': '1'}).toString();
    final db = sqlite3.open(uri, uri: true, mode: OpenMode.readOnly);
    db.execute('PRAGMA mmap_size=0');
    return RegistryRepository(db);
  }

  final Database db;

  void close() => db.close();

  int count() => db.select('SELECT COUNT(*) n FROM persons').first['n'] as int;

  SearchResult search(String query, {int limit = 100}) {
    final q = latinDigits(query.trim());
    if (q.isEmpty) return const SearchResult([], more: false, reading: '');
    final digits = q.replaceAll(RegExp(r'\s'), '');
    if (RegExp(r'^\d+$').hasMatch(digits)) {
      final rows = db.select('SELECT * FROM persons WHERE CI_ID_NUM IN (?, ?) LIMIT 1',
          [int.tryParse(digits) ?? digits, digits.padLeft(9, '0')]);
      return SearchResult(rows.map(Person.fromRow).toList(), more: false, reading: 'رقم هوية');
    }

    final tokens = nameTokens(q);
    final where = <String>[];
    final args = <Object?>[];
    void eq(String col, String token) {
      final v = spaceVariants(token);
      where.add('$col IN (${List.filled(v.length, '?').join(',')})');
      args.addAll(v);
    }

    final reading = switch (tokens.length) {
      1 => 'اسم أول',
      2 => 'اسم وأب',
      3 => 'اسم ثلاثي',
      _ => 'اسم رباعي',
    };
    eq('CI_FIRST_N', tokens[0]);
    if (tokens.length >= 2) eq('CI_FATHER_N', tokens[1]);
    if (tokens.length == 3) {
      // الثلاثي يُكتب «الاسم الأب العائلة» غالباً، وأحياناً «الاسم الأب الجد».
      final v = spaceVariants(tokens[2]);
      final ph = List.filled(v.length, '?').join(',');
      where.add('(CI_FAMILY_N IN ($ph) OR CI_GRAND_N IN ($ph))');
      args
        ..addAll(v)
        ..addAll(v);
    } else if (tokens.length >= 4) {
      eq('CI_GRAND_N', tokens[2]);
      eq('CI_FAMILY_N', tokens.sublist(3).join(' '));
    }
    final rows = db.select(
        'SELECT * FROM persons WHERE ${where.join(' AND ')} LIMIT ${limit + 1}', args);
    final people = rows.take(limit).map(Person.fromRow).toList();
    return SearchResult(people, more: rows.length > limit, reading: reading);
  }

  /// كلمات الاسم بعد التطبيع، مع ضمّ المركّبات: «عبد الله» كلمة واحدة، و«سيف الدين» كذلك.
  static List<String> nameTokens(String q) {
    final w = fold(q).split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
    final out = <String>[];
    var i = 0;
    while (i < w.length) {
      if (i + 1 < w.length && (compoundJoin.contains(w[i]) || compoundTail.contains(w[i + 1]))) {
        out.add('${w[i]} ${w[i + 1]}');
        i += 2;
      } else {
        out.add(w[i]);
        i++;
      }
    }
    return out;
  }
}
