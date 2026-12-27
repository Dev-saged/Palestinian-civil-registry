import 'registry_repository.dart';

/// الاستعلامات التي تُرسل إلى عزلة القاعدة. كلها دوال ساكنة تلتقط قيماً بسيطة فقط،
/// فلا تحمل معها حالة شاشة أو عنصر واجهة (ما لا يمكن نقله بين العزل).
class Q {
  const Q._();

  /// سقف نتائج البحث في الواجهة: كلها تُجلب مرة واحدة (فالتصفية داخل النتائج تشملها كلها)
  /// وتُعرض مئة مئة عند النزول.
  static const searchCap = 3000;

  static SearchResult Function(RegistryRepository) smart(String q, {String sex = '', String region = ''}) =>
      (r) => r.smartSearch(q, sex: sex, region: region, limit: searchCap);

  static SearchResult Function(RegistryRepository) fields(Map<String, String> f, bool flex, bool contains) {
    final copy = Map<String, String>.of(f);
    return (r) => r.fieldSearch(copy, flex: flex, contains: contains, limit: searchCap);
  }

  static PersonDetail? Function(RegistryRepository) detail(String id) => (r) => r.detail(id);

  static Person? Function(RegistryRepository) person(String id) => (r) => r.person(id);

  static KinshipResult? Function(RegistryRepository) kinship(String a, String b) => (r) => r.kinship(a, b);

  static TreeResult? Function(RegistryRepository) tree(String id, bool fromTop, int depth) =>
      (r) => r.tree(id, fromTop: fromTop, maxDepth: depth);

  static List<String> regions(RegistryRepository r) => r.regions();

  static Stats stats(RegistryRepository r) => r.stats();

  static Map<String, Object?> health(RegistryRepository r) => r.health();

  static Map<String, Object?> quality(RegistryRepository r) => r.quality();

  static List<Person> Function(RegistryRepository) qualitySample(String kind, int offset) =>
      (r) => r.qualitySample(kind, offset: offset);

  static int Function(RegistryRepository) deceasedCount(DeceasedFilter f) => (r) => r.deceasedCount(f);

  static List<Person> Function(RegistryRepository) deceased(DeceasedFilter f, int offset) =>
      (r) => r.deceased(f, offset: offset);

  static int Function(RegistryRepository) deceasedCsv(DeceasedFilter f, String path, int max) =>
      (r) => r.exportDeceasedCsv(f, path, max: max);

  static List<Person> Function(RegistryRepository) people(List<String> ids) {
    final copy = List<String>.of(ids);
    return (r) => [for (final i in copy) ?r.person(i)];
  }
}
