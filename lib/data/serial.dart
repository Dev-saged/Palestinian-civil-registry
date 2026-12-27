import 'registry_repository.dart';

/// تحويل نتائج الحسابات الثقيلة إلى JSON وبالعكس، لتُحفظ في الكاش فلا تُعاد كل مرة.
List<List<Object>> _cs(List<Count> l) => [for (final c in l) [c.label, c.n]];
List<Count> _cd(Object? l) => [for (final e in (l as List)) Count(e[0] as String, e[1] as int)];

Map<String, Object?> statsToJson(Stats s) => {
      'persons': s.persons,
      'relations': s.relations,
      'sex': _cs(s.sex),
      'dead': _cs(s.dead),
      'gov': _cs(s.gov),
      'families': _cs(s.families),
      'ages': _cs(s.ages),
      'decades': _cs(s.decades),
    };

Stats statsFromJson(Object? o) {
  final m = o as Map<String, Object?>;
  return Stats(
    persons: m['persons'] as int,
    relations: m['relations'] as int,
    sex: _cd(m['sex']),
    dead: _cd(m['dead']),
    gov: _cd(m['gov']),
    families: _cd(m['families']),
    ages: _cd(m['ages']),
    decades: _cd(m['decades']),
  );
}

