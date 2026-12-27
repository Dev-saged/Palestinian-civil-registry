import 'dart:io';

import 'package:app/data/app_store.dart';
import 'package:app/data/db_assembler.dart';
import 'package:app/data/prep_runner.dart';
import 'package:app/data/prepare_engine.dart';
import 'package:app/data/registry_repository.dart';
import 'package:app/data/serial.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

/// أرقام هوية وهمية تفشل خانة التحقق عمداً — لا تطابق أي شخص حقيقي.
List<int> dummyIds(int n) {
  bool valid(int id) {
    final d = id.toString().padLeft(9, '0').split('').map(int.parse).toList();
    var sum = 0;
    for (var i = 0; i < 9; i++) {
      final v = d[i] * (i.isEven ? 1 : 2);
      sum += v > 9 ? v - 9 : v;
    }
    return sum % 10 == 0;
  }

  final out = <int>[];
  for (var id = 100000001; out.length < n; id++) {
    if (!valid(id)) out.add(id);
  }
  return out;
}

const _cols = [
  'CI_ID_NUM', 'CI_FIRST_ARB', 'CI_FATHER_ARB', 'CI_GRAND_FATHER_ARB', 'CI_FAMILY_ARB',
  'MOTHER_NAME1', 'CI_BIRTH_DT', 'CI_DEAD_DT', 'CI_SEX_CD', 'CI_PERSONAL_CD',
  'CI_BIRTH_TB_CD', 'CI_BIRTH_CD', 'CITTTTY', 'CITY', 'STREET', 'REGON', 'HOUSE_NO',
];

final ids = dummyIds(14);
final g = ids[0], gm = ids[1], f = ids[2], u = ids[3], a = ids[4], me = ids[5], m = ids[6];
final uc1 = ids[7], uc2 = ids[8], mg = ids[9], k = ids[10], kc = ids[11];

/// قاعدة مصغّرة بنفس بنية السجل: عائلة معروفة الأقارب سلفاً.
void buildRaw(String path, {bool withRelations = true}) {
  final db = sqlite3.open(path);
  db.execute('CREATE TABLE persons (CI_ID_NUM INTEGER, ${_cols.skip(1).map((c) => '$c TEXT').join(', ')})');
  final ins = db.prepare('INSERT INTO persons VALUES (${List.filled(17, '?').join(',')})');
  void p(int id, String first, String father, String family, String sex, {String dead = '-'}) =>
      ins.execute([id, first, father, 'سالم', family, 'فاطمة', '01/01/1990', dead, sex,
        '-', '-', '-', 'غزة', 'غزة', '-', '-', '0']);
  p(g, 'إبراهيم', 'سالم', 'الأحمد', 'ذكر', dead: '03/04/2001');
  p(gm, 'آمنة', 'علي', 'الأحمد', 'أنثى');
  p(f, 'أحمد', 'إبراهيم', 'الأحمد', 'ذكر');
  p(u, 'يوسف', 'إبراهيم', 'الأحمد', 'ذكر');
  p(a, 'مريم', 'إبراهيم', 'الأحمد', 'أنثى');
  p(me, 'عبد الله', 'أحمد', 'الأحمد', 'ذكر');
  p(m, 'هدى', 'خليل', 'النجار', 'أنثى');
  p(uc1, 'سامي', 'يوسف', 'الأحمد', 'ذكر');
  p(uc2, 'سلمى', 'يوسف', 'الأحمد', 'أنثى');
  p(mg, 'خليل', 'محمود', 'النجار', 'ذكر');
  p(k, 'كريم', 'خليل', 'النجار', 'ذكر');
  p(kc, 'رامي', 'كريم', 'النجار', 'ذكر');
  ins.close();
  if (withRelations) {
    db.execute('CREATE TABLE Relations (CF_ID_NUM INTEGER, CF_ID_RELATIVE INTEGER, CF_RELATIVE_CD INTEGER)');
    final r = db.prepare('INSERT INTO Relations VALUES (?,?,?)');
    for (final row in [
      [f, g, 1], [f, gm, 2], [u, g, 1], [a, g, 1],
      [me, f, 1], [me, m, 2], [uc1, u, 1], [uc2, u, 1],
      [m, mg, 1], [k, mg, 1], [kc, k, 1],
    ]) {
      r.execute(row);
    }
    r.close();
  }
  db.close();
}

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('reg'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('الترتيب الطبيعي للأجزاء: part2 قبل part10', () {
    expect(DbAssembler.orderParts(['/x/db.part10', '/x/db.part2', '/x/db.part1']),
        ['/x/db.part1', '/x/db.part2', '/x/db.part10']);
  });

  test('تجميع أجزاء مقسّمة وأجزاء ملف مضغوط يعطي نفس القاعدة', () async {
    final raw = '${dir.path}/raw.db';
    buildRaw(raw);
    final bytes = File(raw).readAsBytesSync();
    final third = bytes.length ~/ 3;
    // الأسماء مقصودة: part10 آخر جزء رغم أنه يأتي قبل part2 أبجدياً.
    File('${dir.path}/db.part1').writeAsBytesSync(bytes.sublist(0, third));
    File('${dir.path}/db.part2').writeAsBytesSync(bytes.sublist(third, third * 2));
    File('${dir.path}/db.part10').writeAsBytesSync(bytes.sublist(third * 2));
    final out = '${dir.path}/out.db';
    await DbAssembler.assemble(
        ['${dir.path}/db.part10', '${dir.path}/db.part1', '${dir.path}/db.part2'], out);
    expect(File(out).readAsBytesSync(), bytes);

    final gz = gzip.encode(bytes);
    File('${dir.path}/g.gz.001').writeAsBytesSync(gz.sublist(0, gz.length ~/ 2));
    File('${dir.path}/g.gz.002').writeAsBytesSync(gz.sublist(gz.length ~/ 2));
    final out2 = '${dir.path}/out2.db';
    await DbAssembler.assemble(['${dir.path}/g.gz.002', '${dir.path}/g.gz.001'], out2,
        deleteInputs: true);
    expect(File(out2).readAsBytesSync(), bytes);
    expect(File('${dir.path}/g.gz.001').existsSync(), isFalse);
  });

  test('ملف ليس قاعدة يُرفض برسالة واضحة', () async {
    File('${dir.path}/junk.bin').writeAsStringSync('ليس قاعدة بيانات' * 20);
    expect(() => DbAssembler.assemble(['${dir.path}/junk.bin'], '${dir.path}/o.db'),
        throwsA(isA<AssemblyError>()));
  });

  test('التحضير الكامل: أسماء مطبّعة، FTS، قرابة ممتدة صحيحة، ثم بحث', () async {
    final path = '${dir.path}/citizenDB.db';
    buildRaw(path);
    final steps = <int>{};
    await prepareSync(PrepJob(inputs: const [], dbPath: path, tempDir: '${dir.path}/tmp'),
        (s, _, _) => steps.add(s));
    expect(steps.containsAll([0, 1, 2, 3, 4, 5, 6]), isTrue);

    final db = sqlite3.open(path);
    expect(PrepareEngine.isReady(db), isTrue);
    final n = db.select('SELECT CI_FIRST_N, CI_GRAND_N FROM persons WHERE CI_ID_NUM=?', [g]).first;
    expect(n['CI_FIRST_N'], 'ابراهيم');

    Map<int, int> rel(int person) => {
          for (final r in db.select(
              'SELECT relative_id, relation_type FROM ExtendedRelations WHERE person_id=?', [person]))
            r['relative_id'] as int: r['relation_type'] as int,
        };
    expect(rel(me), {
      g: 101, gm: 102, mg: 103, u: 105, a: 106, k: 107, uc1: 111, uc2: 112, kc: 121,
    });
    expect(db.select("SELECT COUNT(*) c FROM sqlite_master WHERE name LIKE '_prep_%'").first['c'], 0);
    expect(db.select("SELECT rowid FROM persons_fts WHERE persons_fts MATCH 'براه'"), isNotEmpty);
    db.close();

    final repo = RegistryRepository.open(path);
    final byId = repo.smartSearch('$me');
    expect(byId.people.single.fullName, 'عبد الله أحمد سالم الأحمد');
    final byName = repo.smartSearch('عبدالله احمد');
    expect(byName.reading, contains('اسم الأب'));
    expect(byName.people.map((p) => p.id), ['$me']);
    expect(repo.smartSearch('ابراهيم سالم الاحمد').people.single.deceased, isTrue);
    expect(repo.smartSearch('يوسف ابراهيم سالم الاحمد').people.single.id, '$u');
    expect(repo.smartSearch('غير موجود').people, isEmpty);
    repo.close();
  });

  test('الانقطاع في منتصف مرحلة يُستأنف بلا تكرار ولا نقص', () {
    final path = '${dir.path}/c.db';
    buildRaw(path);
    var db = sqlite3.open(path);
    var hits = 0;
    expect(
      () => PrepareEngine(db, chunk: 2, onProgress: (p) {
        if (p.stage == PrepStage.extended && p.fraction > 0.1 && ++hits == 2) {
          throw StateError('انقطاع مصطنع');
        }
      }).run(),
      throwsStateError,
    );
    db.close();
    db = sqlite3.open(path);
    PrepareEngine(db, chunk: 2).run();
    final total = db.select('SELECT COUNT(*) c FROM ExtendedRelations').first['c'];
    db.close();

    final fresh = '${dir.path}/fresh.db';
    buildRaw(fresh);
    final db2 = sqlite3.open(fresh);
    PrepareEngine(db2).run();
    expect(db2.select('SELECT COUNT(*) c FROM ExtendedRelations').first['c'], total);
    // تشغيل ثانٍ على قاعدة جاهزة لا يغيّر شيئاً.
    PrepareEngine(db2).run();
    expect(db2.select('SELECT COUNT(*) c FROM ExtendedRelations').first['c'], total);
    db2.close();
  });

  test('قاعدة بلا جدول العلاقات تُرفض برسالة عربية', () {
    final path = '${dir.path}/bad.db';
    buildRaw(path, withRelations: false);
    final db = sqlite3.open(path);
    expect(() => PrepareEngine(db).run(),
        throwsA(isA<PrepError>().having((e) => e.message, 'message', contains('Relations'))));
    db.close();
  });

  group('المستودع على قاعدة محضّرة', () {
    late RegistryRepository repo;
    setUp(() {
      final path = '${dir.path}/r.db';
      buildRaw(path);
      final db = sqlite3.open(path);
      PrepareEngine(db).run();
      db.close();
      repo = RegistryRepository.open(path);
    });
    tearDown(() => repo.close());

    test('بطاقة الشخص: الوالدان والإخوة والأبناء والقرابة الممتدة', () {
      final d = repo.detail('$f')!;
      expect(d.of(RelGroup.parents).map((r) => (r.label, r.person.id)), [('الأب', '$g'), ('الأم', '$gm')]);
      expect(d.of(RelGroup.siblings).map((r) => r.person.id).toSet(), {'$u', '$a'});
      expect(d.of(RelGroup.siblings).firstWhere((r) => r.person.id == '$a').label, 'أخت لأب');
      expect(d.of(RelGroup.children).map((r) => r.person.id), ['$me']);
      final mine = repo.detail('$me')!;
      expect(mine.of(RelGroup.extended).map((r) => r.label), contains('ابن العم'));
    });

    test('القرابة: ابن العم، والعم، والجد', () {
      final k = repo.kinship('$me', '$uc1')!;
      expect(k.blood, isTrue);
      expect(k.aIs, 'ابن عم');
      expect(repo.kinship('$u', '$me')!.aIs, 'عم');
      expect(repo.kinship('$g', '$me')!.aIs, 'جد');
      expect(repo.kinship('$me', '$kc')!.aIs, 'ابن عمة');
      expect(repo.kinship('$me', '$me')!.same, isTrue);
    });

    test('الشجرة من الجدّ الأول تصل إلى الشخص', () {
      final t = repo.tree('$me')!;
      expect(t.root.person.id, '$g');
      expect(t.path, ['$g', '$f', '$me']);
      expect(t.count, greaterThanOrEqualTo(6));
    });

    test('البحث الذكي يقرأ «الاسم العائلة» و«الكلمات بأي ترتيب»', () {
      expect(repo.smartSearch('سامي الاحمد').people.single.id, '$uc1');
      expect(repo.smartSearch('سامي يوسف').reading, contains('اسم الأب'));
      expect(repo.smartSearch('$me').people.single.id, '$me');
    });

    test('البحث بالحقول والموسّع', () {
      expect(repo.fieldSearch({'first': 'كريم'}).people.single.id, '$k');
      expect(repo.fieldSearch({'family': 'نجار'}, contains: true).people.length, 4);
      expect(repo.fieldSearch({'gender': 'ذكر'}).error, isNotNull);
      // المتوفون من البحث المتقدّم: وحدهم مسموح، ومع اسم العائلة يضيّقون.
      final dead = repo.fieldSearch({'status': 'dead'});
      expect(dead.error, isNull);
      expect(dead.people.map((p) => p.id), ['$g']);
      expect(repo.fieldSearch({'family': 'الأحمد', 'status': 'alive'}).people.any((p) => p.deceased), isFalse);
      expect(repo.fieldSearch({'status': 'alive'}).error, isNotNull);
    });

    test('المتوفون: العدّ والتصدير', () {
      const f = DeceasedFilter();
      expect(repo.deceasedCount(f), 1);
      final out = '${dir.path}/dead.csv';
      expect(repo.exportDeceasedCsv(f, out), 1);
      expect(File(out).readAsStringSync(), contains('إبراهيم'));
      expect(repo.deceasedCount(const DeceasedFilter(fromYear: 2005)), 0);
    });

    test('الإحصاءات والجودة تُحسب وتُحفظ وتُستعاد', () {
      final s = repo.stats();
      expect(s.persons, 12);
      expect(statsFromJson(statsToJson(s)).sex.length, s.sex.length);
      final q = repo.quality();
      expect(q['persons'], 12);
      expect(RegistryRepository.qualityScore(q), inInclusiveRange(0, 100));
      expect(repo.qualitySample('dead').length, 1);
      expect(repo.qualitySample('bad_check').length, 12);
    });

    test('المفضلة والملاحظات وسجل البحث', () {
      final st = AppStore.memory();
      st.setFavorite('$me', 'عبد الله', true);
      expect(st.isFavorite('$me'), isTrue);
      st.setNote('$me', 'ملاحظة');
      expect(st.note('$me'), 'ملاحظة');
      st.logSearch('محمد');
      expect(st.recentSearches(), ['محمد']);
      for (var n = 0; n < 10; n++) {
        st.pushRecent('smart', 'اسم $n', {'q': 'اسم $n'});
      }
      st.pushRecent('fields', 'الأحمد متوفون', {'family': 'الأحمد', 'status': 'dead'});
      final rec = st.recent();
      expect(rec.length, AppStore.recentMax);
      expect(rec.first.kind, 'fields');
      expect(rec.first.body['status'], 'dead');
      st.removeRecent(rec.first.key);
      expect(st.recent().first.label, 'اسم 9');
      st.putCache('cache:x', 'fp1', {'a': 1});
      expect(st.cached('cache:x', 'fp1'), {'a': 1});
      expect(st.cached('cache:x', 'fp2'), isNull);
      st.close();
    });
  });
}
