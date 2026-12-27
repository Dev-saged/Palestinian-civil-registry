import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../config/brand_config.dart';
import '../../core/arabic.dart';
import '../../data/app_store.dart';
import '../../data/export_service.dart';
import '../../data/queries.dart';
import '../../data/registry_controller.dart';
import '../../data/registry_repository.dart';
import '../common/people.dart';
import '../icons/app_icons.dart';
import '../import/import_panel.dart';
import '../motion/motion.dart';
import '../motion/press_scale.dart';
import '../motion/staggered.dart';
import '../v35/kit.dart';

/// شاشة البحث — بنية `index.html` v3.5 نفسها: بطاقة «ابحث في السجل» بخانة ذكية وزر
/// «بحث» داخلها، «بحث متقدّم» يفتح لوحة «البحث بالحقول»، ثم شريط النتائج (العدد،
/// الترتيب، التصدير)، وشرائح التصفية، والبحث داخل النتائج، وبطاقات النتائج.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.controller});

  final RegistryController? controller;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

enum _Filter { all, male, female, alive, dead }

enum _Sort { none, name, family, oldest, youngest, id }

/// الحقول التي تظهر تحت الاسم في بطاقة النتيجة (أداة «الأعمدة» في الأصل).
enum CardField {
  birth('تاريخ الميلاد'),
  age('العمر'),
  region('المحافظة'),
  city('البلدة'),
  mother('اسم الأم'),
  sex('الجنس'),
  birthPlace('مكان الميلاد'),
  street('الشارع'),
  house('رقم المنزل'),
  personal('الحالة الاجتماعية');

  const CardField(this.label);
  final String label;

  static const defaults = {CardField.birth, CardField.age, CardField.region};

  String of(Person p) => switch (this) {
        birth => p.birth,
        age => p.age == null ? '' : '${p.age} سنة',
        region => p.region,
        city => p.city,
        mother => p.mother.isEmpty ? '' : 'الأم: ${p.mother}',
        sex => p.sex,
        birthPlace => p.birthPlace,
        street => p.street,
        house => p.house.isEmpty ? '' : 'منزل ${p.house}',
        personal => p.personal,
      };
}

class _SearchScreenState extends State<SearchScreen> {
  final _smart = TextEditingController();
  final _within = TextEditingController();
  bool _advanced = false;
  bool _flex = true;
  bool _contains = false;
  SearchResult? _result;
  String? _searchError;
  bool _busy = false;
  _Filter _filter = _Filter.all;
  _Sort _sort = _Sort.none;
  late Set<CardField> _cols = _loadCols();

  Set<CardField> _loadCols() {
    final raw = _c?.store.setting('cols');
    if (raw == null || raw.isEmpty) return CardField.defaults;
    final names = raw.split(',');
    final got = {for (final f in CardField.values) if (names.contains(f.name)) f};
    return got.isEmpty ? CardField.defaults : got;
  }

  void _toggleCol(CardField f) {
    setState(() {
      _cols = {..._cols};
      _cols.contains(f) ? _cols.remove(f) : _cols.add(f);
    });
    _c?.store.setSetting('cols', _cols.map((e) => e.name).join(','));
  }
  List<String> _terms = const [];
  final _f = {
    for (final k in ['ssn', 'first', 'father', 'grand', 'family', 'mother', 'birth']) k: TextEditingController(),
  };
  String _sex = '';
  String _region = '';
  String _status = '';
  int? _ms;
  // النتائج كلها في الذاكرة، والظاهر منها يكبر مئة مئة عند النزول.
  static const _page = 100;
  int _visible = _page;
  final _scroll = ScrollController();
  List<String> _regions = const [];

  RegistryController? get _c => widget.controller;
  bool get _hasDb => _c?.hasDatabase ?? false;

  @override
  void dispose() {
    _smart.dispose();
    _within.dispose();
    _scroll.dispose();
    for (final c in _f.values) {
      c.dispose();
    }
    super.dispose();
  }

  String get _reading {
    final q = _smart.text.trim();
    if (q.isEmpty) return '';
    if (RegExp(r'^[0-9\u0660-\u0669\s]+$').hasMatch(q)) return 'رقم هوية';
    final words = q.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    return switch (words) { 1 => 'اسم أول أو عائلة', 2 => 'اسم وأب', 3 => 'اسم ثلاثي', _ => 'اسم رباعي' };
  }

  Future<void> _go(Future<SearchResult> Function() q, String kind, String label, Map<String, Object?> body,
      List<String> terms) async {
    if (_busy) return;
    Haptics.confirm(context);
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final sw = Stopwatch()..start();
    try {
      final r = await q();
      sw.stop();
      if (r.people.isNotEmpty) _c!.store.pushRecent(kind, label, body);
      if (!mounted) return;
      setState(() {
        _ms = sw.elapsedMilliseconds;
        _visible = _page;
        _result = r;
        _searchError = r.error;
        _terms = terms;
        _filter = _Filter.all;
        _within.clear();
      });
    } catch (e) {
      if (mounted) setState(() => _searchError = 'تعذّر البحث: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _search([String? text]) {
    final c = _c;
    final q = (text ?? _smart.text).trim();
    if (c == null || !c.hasDatabase || q.isEmpty) return;
    if (text != null) _smart.text = text;
    _go(() => c.run(Q.smart(q)), 'smart', q, {'q': q}, fold(q).split(RegExp(r'\s+')));
  }

  void _searchFields() {
    final c = _c;
    if (c == null || !c.hasDatabase) return;
    final m = {
      for (final e in _f.entries) e.key: e.value.text,
      'gender': _sex,
      'region': _region,
      'status': _status,
    };
    final words = [for (final k in ['first', 'father', 'grand', 'family']) _f[k]!.text.trim()]
        .where((x) => x.isNotEmpty)
        .toList();
    _go(() => c.run(Q.fields(m, _flex, _contains)), 'fields', _fieldsLabel(m),
        {...m, 'flex': _flex, 'contains': _contains}, words.map(fold).toList());
  }

  /// وصف البحث بالحقول في شريط العمليات الأخيرة (`recentSearchLabel`).
  static String _fieldsLabel(Map<String, String> m) {
    String t(String k) => (m[k] ?? '').trim();
    final parts = <String>[
      if (t('ssn').isNotEmpty) 'هوية: ${t('ssn')}',
      for (final k in ['first', 'father', 'grand', 'family']) if (t(k).isNotEmpty) t(k),
      if (t('mother').isNotEmpty) 'أم: ${t('mother')}',
      if (t('birth').isNotEmpty) t('birth'),
      if (t('gender').isNotEmpty) t('gender'),
      if (t('region').isNotEmpty) t('region'),
      if (t('status') == 'dead') 'متوفون',
      if (t('status') == 'alive') 'أحياء',
    ];
    return parts.isEmpty ? 'بحث' : parts.join(' ');
  }

  void _applyRecent(RecentSearch r) {
    Haptics.tick(context);
    if (r.kind == 'smart') {
      _search(r.body['q']?.toString() ?? r.label);
      return;
    }
    String b(String k) => r.body[k]?.toString() ?? '';
    for (final e in _f.entries) {
      e.value.text = b(e.key);
    }
    setState(() {
      _sex = b('gender');
      _region = b('region');
      _status = b('status');
      _flex = r.body['flex'] != false;
      _contains = r.body['contains'] == true;
      _advanced = true;
      if (_region.isNotEmpty && !_regions.contains(_region)) _regions = [..._regions, _region];
    });
    _loadRegions();
    _searchFields();
  }

  Future<void> _loadRegions() async {
    final c = _c;
    if (c == null || !c.hasDatabase || _regions.isNotEmpty) return;
    try {
      final r = await c.run(Q.regions);
      if (mounted) setState(() => _regions = r);
    } catch (_) {}
  }

  List<Person> get _shown {
    final all = _result?.people ?? const <Person>[];
    final w = fold(_within.text.trim());
    var l = all.where((p) => switch (_filter) {
          _Filter.all => true,
          _Filter.male => p.sex == 'ذكر',
          _Filter.female => p.female,
          _Filter.alive => !p.deceased,
          _Filter.dead => p.deceased,
        });
    if (w.isNotEmpty) l = l.where((p) => fold(p.fullName).contains(w) || p.id.startsWith(w));
    final out = l.toList();
    int y(Person p) => Person.yearOf(p.birth) ?? 9999;
    switch (_sort) {
      case _Sort.name:
        out.sort((a, b) => a.fullName.compareTo(b.fullName));
      case _Sort.family:
        out.sort((a, b) => '${a.family} ${a.fullName}'.compareTo('${b.family} ${b.fullName}'));
      case _Sort.id:
        out.sort((a, b) => a.id.compareTo(b.id));
      case _Sort.oldest:
        out.sort((a, b) => y(a).compareTo(y(b)));
      case _Sort.youngest:
        out.sort((a, b) => y(b).compareTo(y(a)));
      case _Sort.none:
        break;
    }
    return out;
  }

  Future<void> _export() async {
    final people = _shown;
    if (people.isEmpty) return;
    final path = await ExportService.peopleCsv(people, 'نتائج-البحث');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${people.length} سجلاً — حُفظ في ${ExportService.folderName} / ${ExportService.tables}')));
    await ExportService.share(path);
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) return _body(context);
    return ListenableBuilder(listenable: c, builder: (context, _) => _body(context));
  }

  Widget _body(BuildContext context) {
    final v = context.v;
    final c = _c;
    final phase = c?.phase ?? RegistryPhase.empty;
    final busy = phase == RegistryPhase.preparing || phase == RegistryPhase.failed;
    final recent = _hasDb ? c!.store.recent() : const <RecentSearch>[];
    var i = 0;

    final shown = _result == null ? const <Person>[] : _shown;
    final count = math.min(_visible, shown.length);
    final head = <Widget>[
        StaggeredEntrance(
          index: i++,
          child: V35Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CardTitle('ابحث في السجل', icon: AppIconData.search),
                const SizedBox(height: 14),
                _SmartInput(
                  controller: _smart,
                  busy: _busy,
                  enabled: _hasDb,
                  onChanged: () => setState(() {}),
                  onSubmit: _search,
                ),
                if (_reading.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text('قُرئ كـ $_reading', style: TextStyle(fontSize: 12, color: V35.brassDeep)),
                ],
                const SizedBox(height: 10),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: PressScale(
                    onTap: () {
                      Haptics.tick(context);
                      setState(() => _advanced = !_advanced);
                      _loadRegions();
                    },
                    child: AnimatedContainer(
                      duration: context.motionEnabled ? MotionSpecs.press : Duration.zero,
                      constraints: const BoxConstraints(minHeight: 46),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: _advanced ? V35.teal800.withValues(alpha: 0.08) : null,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('بحث متقدّم',
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: v.accentText)),
                          const SizedBox(width: 8),
                          AnimatedRotation(
                            turns: _advanced ? -0.25 : 0.25,
                            duration: context.motionEnabled ? MotionSpecs.swap : Duration.zero,
                            child: AppIcon(AppIconData.chevron, size: 16, color: v.accentText),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                if (recent.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _Dashed(color: v.line),
                  const SizedBox(height: 10),
                  _RecentRow(
                    items: recent,
                    onTap: _applyRecent,
                    onRemove: (r) {
                      c!.store.removeRecent(r.key);
                      setState(() {});
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: context.motionEnabled ? MotionSpecs.swap : Duration.zero,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _advanced ? _advancedPanel(context) : const SizedBox(width: double.infinity),
        ),
        const SizedBox(height: 14),
        if (busy)
          V35Card(child: ImportPanel(controller: c!))
        else if (!_hasDb)
          StaggeredEntrance(index: i++, child: _NoDatabase(controller: c))
        else if (_searchError != null)
          V35Card(child: Text(_searchError!, style: const TextStyle(color: V35.danger, fontSize: 14)))
        else if (_result == null)
          StaggeredEntrance(index: i++, child: _StartCard(count: c!.personCount))
        else
          ..._results(context, shown),
    ];
    return RefreshIndicator(
      // السحب للأسفل من أعلى الشاشة يمسح البحث والنتائج.
      onRefresh: _clear,
      color: V35.teal800,
      backgroundColor: v.card,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.extentAfter < 900 && _visible < shown.length) {
            setState(() => _visible += _page);
          }
          return false;
        },
        child: CustomScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(14, 16, 14, 0),
              sliver: SliverList.list(children: head),
            ),
            if (count > 0)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                sliver: SliverList.builder(
                  itemCount: count,
                  itemBuilder: (context, k) => k < 12
                      ? StaggeredEntrance(index: k, child: _RCard(p: shown[k], controller: _c!, terms: _terms, cols: _cols))
                      : _RCard(p: shown[k], controller: _c!, terms: _terms, cols: _cols),
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 28),
              sliver: SliverList.list(children: [
                if (shown.isNotEmpty) _ShownCount(shown: count, total: shown.length, more: _result!.more),
                const SizedBox(height: 20),
                const _Footer(),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  /// يمسح البحث: الحقل، النتائج، التصفية، والبحث داخل النتائج.
  Future<void> _clear() async {
    Haptics.tick(context);
    _smart.clear();
    _within.clear();
    setState(() {
      _result = null;
      _searchError = null;
      _filter = _Filter.all;
      _visible = _page;
      _ms = null;
    });
  }

  Widget _advancedPanel(BuildContext context) {
    final v = context.v;
    Widget field(String key, String label, String hint, {bool numeric = false}) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: v.ink)),
            const SizedBox(height: 6),
            TextField(
              controller: _f[key],
              keyboardType: numeric ? TextInputType.number : TextInputType.text,
              autocorrect: false,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _searchFields(),
              style: numeric ? mono(15, v.ink) : TextStyle(fontSize: 15, color: v.ink),
              decoration: v35Input(context, hint),
            ),
          ],
        );
    Widget select(String label, String value, List<String> options, ValueChanged<String> on,
            {Map<String, String> labels = const {}}) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: v.ink)),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              initialValue: value,
              isExpanded: true,
              icon: RotatedBox(quarterTurns: 3, child: AppIcon(AppIconData.chevron, size: 16, color: v.muted)),
              decoration: v35Input(context, ''),
              items: [
                const DropdownMenuItem(value: '', child: Text('الكل')),
                for (final o in options) DropdownMenuItem(value: o, child: Text(labels[o] ?? o)),
              ],
              onChanged: (x) => on(x ?? ''),
            ),
          ],
        );
    Widget pair(Widget a, Widget b) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: a),
            const SizedBox(width: 12),
            Expanded(child: b),
          ]),
        );
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: V35Card(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: v.paper2,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                border: Border(bottom: BorderSide(color: v.line)),
              ),
              child: const CardTitle('البحث بالحقول',
                  icon: AppIconData.filter, sub: 'حقلان على الأقل، أو رقم الهوية وحده، أو تاريخ الميلاد وحده، أو «متوفى» لعرض المتوفين'),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: field('ssn', 'رقم الهوية', 'مثال: 412345678', numeric: true),
                  ),
                  pair(field('first', 'الاسم الأول', 'الاسم الأول'), field('father', 'اسم الأب', 'اسم الأب')),
                  pair(field('grand', 'اسم الجد', 'اسم الجد'), field('family', 'اسم العائلة', 'اسم العائلة')),
                  pair(field('mother', 'اسم الأم', 'اسم الأم'),
                      field('birth', 'تاريخ الميلاد', 'يوم/شهر/سنة', numeric: true)),
                  pair(select('الجنس', _sex, const ['ذكر', 'أنثى'], (x) => setState(() => _sex = x)),
                      select('الحالة', _status, const ['alive', 'dead'], (x) => setState(() => _status = x),
                          labels: const {'alive': 'على قيد الحياة', 'dead': 'متوفى'})),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: select('المحافظة', _region, _regions, (x) => setState(() => _region = x)),
                  ),
                  _Check(
                    value: _flex,
                    label: 'بحث مرن (تجاهل الهمزات والتشكيل وأشكال الألف)',
                    onChanged: (x) => setState(() => _flex = x),
                  ),
                  _Check(
                    value: _contains,
                    label: 'بحث موسّع (يطابق أي جزء من الاسم)',
                    onChanged: (x) => setState(() => _contains = x),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _hasDb && !_busy ? _searchFields : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: V35.teal800,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(_busy ? 'يبحث…' : 'ابحث بالحقول',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _results(BuildContext context, List<Person> shown) {
    final v = context.v;
    final r = _result!;
    final all = r.people;
    int n(bool Function(Person) t) => all.where(t).length;
    if (all.isEmpty) {
      return [
        V35Card(
          child: EmptyState(
            title: 'لا نتائج',
            hint: r.reading.isEmpty
                ? 'جرّب كلمة أقل، أو افتح «بحث متقدّم».'
                : 'قُرئ كـ ${r.reading}. جرّب كلمة أقل، أو افتح «بحث متقدّم».',
          ),
        ),
      ];
    }
    return [
      Row(
        children: [
          Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(color: V35.teal800, borderRadius: BorderRadius.circular(12)),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const AppIcon(AppIconData.list, size: 18, color: Colors.white),
                const SizedBox(width: 8),
                const Text('النتائج:',
                    style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(width: 6),
                Mono(r.more ? '+${fmtNum(all.length)}' : fmtNum(all.length),
                    size: 15, color: V35.brassLight, weight: FontWeight.w600),
                if (_ms != null) ...[
                  const SizedBox(width: 10),
                  Mono(_ms! < 1000 ? '${_ms}ms' : '${(_ms! / 1000).toStringAsFixed(1)}s',
                      size: 12, color: Colors.white70),
                ],
              ],
            ),
          ),
          const Spacer(),
          PopupMenuButton<_Sort>(
            tooltip: 'الترتيب',
            onSelected: (s) => setState(() => _sort = s),
            itemBuilder: (_) => [
              for (final (s, t) in const [
                (_Sort.none, 'الصلة (الافتراضي)'),
                (_Sort.name, 'الاسم الأول (أ ← ي)'),
                (_Sort.family, 'العائلة (أ ← ي)'),
                (_Sort.oldest, 'الميلاد: الأقدم أولاً'),
                (_Sort.youngest, 'الميلاد: الأحدث أولاً'),
                (_Sort.id, 'رقم الهوية'),
              ])
                CheckedPopupMenuItem(value: s, checked: _sort == s, child: Text(t)),
            ],
            child: const IgnorePointer(child: ToolButton(onTap: null, icon: AppIconData.sort)),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<CardField>(
            tooltip: 'الحقول الظاهرة في البطاقة',
            onSelected: _toggleCol,
            itemBuilder: (_) => [
              const PopupMenuItem(enabled: false, child: Text('الحقول الظاهرة في البطاقة')),
              for (final f in CardField.values)
                CheckedPopupMenuItem(value: f, checked: _cols.contains(f), child: Text(f.label)),
            ],
            child: const IgnorePointer(child: ToolButton(onTap: null, icon: AppIconData.columns)),
          ),
          const SizedBox(width: 8),
          ToolButton(onTap: _export, label: 'تصدير', icon: AppIconData.download, primary: true),
        ],
      ),
      if (r.more) ...[
        const SizedBox(height: 8),
        Text('أكثر من ${fmtNum(all.length)} نتيجة — أضف اسم الأب أو العائلة أو المحافظة للتضييق',
            style: TextStyle(fontSize: 12.5, color: v.muted)),
      ],
      if (r.reading.isNotEmpty) ...[
        const SizedBox(height: 6),
        Text(r.reading, style: TextStyle(fontSize: 12, color: V35.brassDeep)),
      ],
      const SizedBox(height: 4),
      Text('النتائج تبقى حتى تسحب الشاشة للأسفل من أعلاها لمسحها.', style: TextStyle(fontSize: 11.5, color: v.muted)),
      const SizedBox(height: 12),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final (f, label, count) in [
              (_Filter.all, 'الكل', all.length),
              (_Filter.male, 'ذكور', n((p) => p.sex == 'ذكر')),
              (_Filter.female, 'إناث', n((p) => p.female)),
              (_Filter.alive, 'أحياء', n((p) => !p.deceased)),
              (_Filter.dead, 'متوفون', n((p) => p.deceased)),
            ]) ...[
              QChip(
                  label: label,
                  count: count,
                  on: _filter == f,
                  onTap: () => setState(() {
                        _filter = f;
                        _visible = _page;
                      })),
              const SizedBox(width: 8),
            ],
          ],
        ),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _within,
        onChanged: (_) => setState(() => _visible = _page),
        decoration: v35Input(context, 'ابحث داخل كل النتائج (اسم، عائلة، أو رقم)…').copyWith(
          fillColor: v.card,
          prefixIcon: Padding(
            padding: const EdgeInsetsDirectional.only(start: 12, end: 6),
            child: AppIcon(AppIconData.search, size: 18, color: V35.brassDeep),
          ),
          prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 48),
        ),
      ),
      const SizedBox(height: 12),
      if (shown.isEmpty) Text('لا شيء يطابق التصفية.', style: TextStyle(fontSize: 13, color: v.muted)),
    ];
  }
}

/// خانة البحث الذكي بزرّها الداخلي (`.smart-input`).
class _SmartInput extends StatelessWidget {
  const _SmartInput({
    required this.controller,
    required this.busy,
    required this.enabled,
    required this.onChanged,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final bool busy, enabled;
  final VoidCallback onChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 6, 6),
      decoration: BoxDecoration(
        color: v.paper2,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: v.lineStrong, width: 1.5),
      ),
      child: Row(
        children: [
          AppIcon(AppIconData.search, size: 22, color: V35.brassDeep),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: (_) => onChanged(),
              onSubmitted: (_) => onSubmit(),
              textInputAction: TextInputAction.search,
              autocorrect: false,
              enableSuggestions: false,
              style: TextStyle(fontSize: 17, color: v.ink),
              decoration: InputDecoration(
                hintText: 'اسم كامل أو جزء منه، أو رقم هوية',
                hintStyle: TextStyle(fontSize: 16, color: v.muted.withValues(alpha: 0.85)),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            IconButton(
              tooltip: 'مسح',
              onPressed: () {
                controller.clear();
                onChanged();
              },
              icon: AppIcon(AppIconData.close, size: 18, color: v.muted),
            ),
          PressScale(
            onTap: enabled && !busy && controller.text.trim().isNotEmpty ? onSubmit : () {},
            child: Container(
              constraints: const BoxConstraints(minHeight: 50, minWidth: 64),
              padding: const EdgeInsets.symmetric(horizontal: 18),
              decoration: BoxDecoration(
                color: enabled ? V35.teal800 : V35.teal800.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: V35.teal900),
              ),
              alignment: Alignment.center,
              child: Text(busy ? '…' : 'بحث',
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
    );
  }
}

/// بطاقة نتيجة (`.rcard`).
class _RCard extends StatefulWidget {
  const _RCard({required this.p, required this.controller, required this.terms, this.cols = CardField.defaults});
  final Person p;
  final RegistryController controller;
  final List<String> terms;
  final Set<CardField> cols;

  @override
  State<_RCard> createState() => _RCardState();
}

class _RCardState extends State<_RCard> {
  late bool _fav = widget.controller.store.isFavorite(widget.p.id);

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    final p = widget.p;
    final sub = [for (final f in CardField.values) if (widget.cols.contains(f)) f.of(p)]
        .where((x) => x.isNotEmpty && x != '-')
        .join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: PressScale(
        onTap: () => openPerson(context, widget.controller, p.id),
        child: Container(
          constraints: const BoxConstraints(minHeight: 86),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: v.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _fav ? V35.brass : v.line, width: _fav ? 1.5 : 1),
            boxShadow: v.shadow,
          ),
          child: Row(
            children: [
              Avatar(p),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    HighlightName(p.fullName.isEmpty ? 'بلا اسم مسجّل' : p.fullName,
                        terms: widget.terms,
                        style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: v.ink)),
                    if (sub.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: v.muted)),
                    ],
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Mono(p.id, size: 13, color: v.accentText),
                        const SizedBox(width: 4),
                        SizedBox(
                          width: 36,
                          height: 30,
                          child: IconButton(
                            tooltip: 'نسخ رقم الهوية',
                            padding: EdgeInsets.zero,
                            onPressed: () async {
                              await Clipboard.setData(ClipboardData(text: p.id));
                              if (!context.mounted) return;
                              Haptics.tick(context);
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(const SnackBar(content: Text('نُسخ رقم الهوية')));
                            },
                            icon: AppIcon(AppIconData.copy, size: 16, color: v.muted),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: _fav ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
                    onPressed: () {
                      Haptics.confirm(context);
                      setState(() => _fav = !_fav);
                      widget.controller.store.setFavorite(p.id, p.fullName, _fav);
                    },
                    icon: AppIcon(AppIconData.star, size: 20, color: _fav ? V35.brass : v.muted),
                  ),
                  Pill(p.deceased ? 'متوفى' : 'حي', color: p.deceased ? v.muted : v.accentText),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// قبل أول بحث: الختم باهتاً وسطر يشرح (`#emptySeal`).
class _StartCard extends StatelessWidget {
  const _StartCard({this.count});
  final int? count;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    return V35Card(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 44),
      child: Column(
        children: [
          const Seal(size: 130, opacity: 0.55),
          const SizedBox(height: 26),
          Text('ابدأ البحث في السجل', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: v.textStrong)),
          const SizedBox(height: 10),
          Text('اكتب اسماً أو جزءاً منه بأي ترتيب، أو رقم هوية. لمزيد من التحكم افتح «بحث متقدّم».',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 14.5, color: v.muted, height: 1.6)),
          if (count != null) ...[
            const SizedBox(height: 16),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('في القاعدة ', style: TextStyle(fontSize: 13, color: v.muted)),
                Mono(fmt(count!), size: 14, color: v.accentText, weight: FontWeight.w600),
                Text(' شخصاً', style: TextStyle(fontSize: 13, color: v.muted)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// بلا قاعدة: زر الاستيراد وخطوات ما يحدث.
class _NoDatabase extends StatelessWidget {
  const _NoDatabase({required this.controller});
  final RegistryController? controller;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    final copying = controller?.phase == RegistryPhase.copying;
    const steps = [
      ('اختر الملف', 'ملف واحد، أو كل الأجزاء المقسّمة معاً، أو ملف مضغوط ‎.gz'),
      ('يُجمَّع ويُفحص', 'تُوصل الأجزاء بترتيبها ويُتحقق أنها قاعدة السجل'),
      ('يُجهَّز في الخلفية', 'الفهارس والأسماء والقرابة، حتى ولو خرجت من التطبيق'),
    ];
    return V35Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: Seal(size: 96, opacity: 0.6)),
          const SizedBox(height: 18),
          Text('لا قاعدة على الهاتف بعد', textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: v.textStrong)),
          const SizedBox(height: 18),
          FilledButton(
            onPressed: copying ? null : () => controller?.pick(),
            style: FilledButton.styleFrom(
              backgroundColor: V35.teal800,
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text(copying ? 'يُنسخ الملف إلى التطبيق…' : 'اختر ملف قاعدة السجل',
                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 20),
          for (final (i, s) in steps.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: V35.brass.withValues(alpha: 0.15), shape: BoxShape.circle),
                    child: Mono('${i + 1}', size: 13, color: V35.brassDeep, weight: FontWeight.w600),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.$1, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: v.ink)),
                        Text(s.$2, style: TextStyle(fontSize: 12.5, color: v.muted)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    return V35Card(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
      child: Column(
        children: [
          const Seal(size: 40),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(children: [
              TextSpan(text: 'جميع الحقوق محفوظة © ${DateTime.now().year} — تصميم وتطوير '),
              TextSpan(text: BrandConfig.author, style: const TextStyle(color: V35.brassDeep, fontWeight: FontWeight.w700)),
            ]),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: v.muted, height: 1.6),
          ),
        ],
      ),
    );
  }
}

class _Check extends StatelessWidget {
  const _Check({required this.value, required this.label, required this.onChanged});
  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Checkbox(value: value, onChanged: (x) => onChanged(x ?? false), activeColor: V35.teal800),
              Expanded(child: Text(label, style: TextStyle(fontSize: 13.5, color: context.v.ink))),
            ],
          ),
        ),
      );
}

class _Dashed extends StatelessWidget {
  const _Dashed({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (_, c) => Row(
          children: List.generate(
            (c.maxWidth / 8).floor(),
            (i) => Container(width: 4, height: 1, margin: const EdgeInsets.only(left: 4), color: color),
          ),
        ),
      );
}

/// شريط «عمليات بحث أخيرة» كما في الأصل: سطر واحد يُمرَّر أفقياً، شرائح صغيرة بلا التفاف.
/// البحث بالحقول يحمل أيقونة المرشّح ليُميَّز عن البحث الذكي؛ الضغط المطوّل يحذف العملية.
class _RecentRow extends StatelessWidget {
  const _RecentRow({required this.items, required this.onTap, required this.onRemove});

  final List<RecentSearch> items;
  final ValueChanged<RecentSearch> onTap;
  final ValueChanged<RecentSearch> onRemove;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            AppIcon(AppIconData.history, size: 15, color: v.muted),
            const SizedBox(width: 6),
            Text('عمليات بحث أخيرة', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: v.muted)),
            const Spacer(),
            Text('اضغط مطوّلاً للحذف', style: TextStyle(fontSize: 11, color: v.muted.withValues(alpha: 0.8))),
          ],
        ),
        const SizedBox(height: 4),
        SizedBox(
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final r = items[i];
              final isId = RegExp(r'^[0-9]+$').hasMatch(r.label);
              return Center(
                child: Semantics(
                  button: true,
                  label: 'أعد البحث: ${r.label}',
                  child: PressScale(
                    onTap: () => onTap(r),
                    child: GestureDetector(
                      onLongPress: () {
                        HapticFeedback.mediumImpact();
                        onRemove(r);
                      },
                      child: Container(
                        height: 36,
                        constraints: const BoxConstraints(maxWidth: 220),
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        decoration: BoxDecoration(
                          color: v.paper2,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: v.lineStrong),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (r.kind == 'fields') ...[
                              AppIcon(AppIconData.filter, size: 13, color: V35.brassDeep),
                              const SizedBox(width: 6),
                            ],
                            Flexible(
                              child: isId
                                  ? Mono(r.label, size: 12.5, color: v.accentText)
                                  : Text(r.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: v.accentText)),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// «عُرض 200 من 3,000» تحت القائمة؛ يزيد وحده عند النزول.
class _ShownCount extends StatelessWidget {
  const _ShownCount({required this.shown, required this.total, required this.more});
  final int shown, total;
  final bool more;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    final done = shown >= total;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : shown / total,
              minHeight: 4,
              backgroundColor: v.line,
              color: V35.brass,
            ),
          ),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(children: [
              const TextSpan(text: 'عُرض '),
              TextSpan(text: '\u2066${fmtNum(shown)}\u2069', style: TextStyle(fontFamily: AppTheme.mono, color: v.accentText)),
              const TextSpan(text: ' من '),
              TextSpan(
                  text: '\u2066${more ? '+' : ''}${fmtNum(total)}\u2069',
                  style: TextStyle(fontFamily: AppTheme.mono, color: v.accentText)),
              TextSpan(text: done ? '' : ' — انزل لعرض المزيد'),
            ]),
            style: TextStyle(fontSize: 12.5, color: v.muted),
          ),
        ],
      ),
    );
  }
}
