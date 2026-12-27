import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../data/registry_controller.dart';
import '../../data/queries.dart';
import '../../data/registry_repository.dart';
import '../common/people.dart';
import '../icons/app_icons.dart';
import '../import/import_panel.dart';
import '../motion/motion.dart';
import '../motion/press_scale.dart';
import '../motion/staggered.dart';

/// شاشة البحث — نفس بنية `index.html` v3.5: خانة ذكية واحدة هي البطل، ثم
/// «بحث متقدّم» بتسعة حقول خلف كشف تدريجي، ومفتاحا «مرن» و«موسّع» كما هما
/// (المرن مفعَّل افتراضياً، كما في الأصل).
///
/// الحقول وأسماؤها مأخوذة من النموذج الفعلي: f_ssn, f_first, f_father, f_grand,
/// f_family, f_mother, f_gender, f_region, f_birth.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, this.controller});

  /// حالة القاعدة. بلا قاعدة: الزر الرئيسي يستورد الملف بدل البحث.
  final RegistryController? controller;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _smart = TextEditingController();
  bool _advanced = false;
  bool _flex = true;
  bool _contains = false;
  SearchResult? _result;
  String? _searchError;
  bool _busy = false;
  final _f = {
    for (final k in ['ssn', 'first', 'father', 'grand', 'family', 'mother', 'birth'])
      k: TextEditingController(),
  };
  String _sex = '';
  String _region = '';
  List<String> _regions = const [];

  bool get _hasDb => widget.controller?.hasDatabase ?? false;

  Future<void> _go(Future<SearchResult> Function() q, String log) async {
    if (_busy) return;
    Haptics.confirm(context);
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final r = await q();
      widget.controller!.store.logSearch(log);
      if (!mounted) return;
      setState(() {
        _result = r;
        _searchError = r.error;
      });
    } catch (e) {
      if (mounted) setState(() => _searchError = 'تعذّر البحث: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _search([String? text]) {
    final c = widget.controller;
    final q = (text ?? _smart.text).trim();
    if (c == null || !c.hasDatabase || q.isEmpty) return;
    if (text != null) _smart.text = text;
    _go(() => c.run(Q.smart(q, sex: _sex, region: _region)), q);
  }

  void _searchFields() {
    final c = widget.controller;
    if (c == null || !c.hasDatabase) return;
    final m = {for (final e in _f.entries) e.key: e.value.text, 'gender': _sex, 'region': _region};
    final log = [for (final e in _f.values) e.text.trim()].where((x) => x.isNotEmpty).join(' ');
    _go(() => c.run(Q.fields(m, _flex, _contains)), log);
  }

  Future<void> _loadRegions() async {
    final c = widget.controller;
    if (c == null || !c.hasDatabase || _regions.isNotEmpty) return;
    try {
      final r = await c.run(Q.regions);
      if (mounted) setState(() => _regions = r);
    } catch (_) {}
  }

  @override
  void dispose() {
    _smart.dispose();
    for (final c in _f.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// قراءة ما كُتب: رقم أم اسم، وكم كلمة — تُعرض للمستخدم قبل أن يبحث.
  String get _reading {
    final q = _smart.text.trim();
    if (q.isEmpty) return '';
    final digits = RegExp(r'^[0-9\u0660-\u0669]+$');
    if (digits.hasMatch(q.replaceAll(RegExp(r'\s'), ''))) return 'رقم هوية';
    final words = q.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    return switch (words) {
      1 => 'اسم أول',
      2 => 'اسم وأب',
      3 => 'اسم ثلاثي',
      _ => 'اسم رباعي',
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    if (c == null) return _body(context);
    return ListenableBuilder(listenable: c, builder: (context, _) => _body(context));
  }

  Widget _body(BuildContext context) {
    final b = context.brand;
    final t = Theme.of(context);
    final reading = _reading;
    final c = widget.controller;
    final phase = c?.phase ?? RegistryPhase.empty;
    final busy = phase == RegistryPhase.preparing || phase == RegistryPhase.failed;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      children: [
        StaggeredEntrance(
          index: 0,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            decoration: BoxDecoration(
              color: b.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: b.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _smart,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _search(),
                  textInputAction: TextInputAction.search,
                  autocorrect: false,
                  enableSuggestions: false,
                  style: t.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                    hintText: 'اسم كامل أو جزء منه، أو رقم هوية',
                    hintStyle: t.textTheme.bodyLarge?.copyWith(color: b.mute),
                    prefixIcon: Padding(
                      padding: const EdgeInsetsDirectional.only(start: 12, end: 8),
                      child: AppIcon(AppIconData.search, size: 20, color: t.colorScheme.primary),
                    ),
                    prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 48),
                    suffixIcon: _smart.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'مسح',
                            onPressed: () {
                              _smart.clear();
                              setState(() {});
                            },
                            icon: AppIcon(AppIconData.close, size: 18, color: b.mute),
                          ),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
                if (reading.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  _Tag(label: 'قُرئ كـ $reading'),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        // زر رئيسي واحد يفعل شيئاً فعلاً: بلا قاعدة، المهمة هي استيرادها لا البحث.
        if (busy)
          ImportPanel(controller: c!)
        else
          StaggeredEntrance(
            index: 1,
            child: FilledButton(
              onPressed: switch (phase) {
                RegistryPhase.ready => _smart.text.trim().isEmpty || _busy ? null : _search,
                RegistryPhase.copying => null,
                _ => () {
                    Haptics.tick(context);
                    c?.pick();
                  },
              },
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                textStyle: t.textTheme.titleMedium,
              ),
              child: Text(switch (phase) {
                RegistryPhase.ready => _busy ? 'يبحث…' : 'ابحث',
                RegistryPhase.copying => 'يُنسخ الملف إلى التطبيق…',
                _ => 'اختر ملف قاعدة السجل',
              }),
            ),
          ),
        if (phase == RegistryPhase.copying) ...[
          const SizedBox(height: 8),
          Text('الملفات الكبيرة تأخذ دقائق في النسخ. لا تغلق التطبيق.',
              style: t.textTheme.bodySmall, textAlign: TextAlign.center),
        ],
        if (phase == RegistryPhase.empty || phase == RegistryPhase.copying) ...[
          const SizedBox(height: 28),
          StaggeredEntrance(index: 2, child: _FirstRunSteps()),
        ],
        if (_hasDb && _searchError != null) ...[
          const SizedBox(height: 16),
          Text(_searchError!, style: t.textTheme.bodyMedium?.copyWith(color: b.danger)),
        ],
        if (_hasDb && _result != null) ...[
          const SizedBox(height: 20),
          _Results(result: _result!, controller: c!),
        ],
        if (_hasDb && _result == null) ...[
          if (c!.personCount != null) ...[
            const SizedBox(height: 14),
            Text('في القاعدة ${fmtNum(c.personCount!)} شخصاً',
                style: t.textTheme.bodySmall, textAlign: TextAlign.center),
          ],
          _Recent(items: c.store.recentSearches(), onTap: _search),
        ],
        const SizedBox(height: 24),
        StaggeredEntrance(
          index: 3,
          child: _AdvancedSection(
            open: _advanced,
            onToggle: () {
              Haptics.tick(context);
              setState(() => _advanced = !_advanced);
              _loadRegions();
            },
            fields: _f,
            sex: _sex,
            region: _region,
            regions: _regions,
            onSex: (v) => setState(() => _sex = v),
            onRegion: (v) => setState(() => _region = v),
            onSearch: _hasDb && !_busy ? _searchFields : null,
            flex: _flex,
            contains: _contains,
            onFlex: (v) => setState(() => _flex = v),
            onContains: (v) => setState(() => _contains = v),
          ),
        ),
      ],
    );
  }
}

/// شريحة هادئة — تقرأ ولا تُضغط، فلا تبدو زراً.
class _Tag extends StatelessWidget {
  const _Tag({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final b = context.brand;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: b.accent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: b.accent),
      ),
    );
  }
}

class _AdvancedSection extends StatelessWidget {
  const _AdvancedSection({
    required this.open,
    required this.onToggle,
    required this.flex,
    required this.contains,
    required this.onFlex,
    required this.onContains,
    required this.fields,
    required this.sex,
    required this.region,
    required this.regions,
    required this.onSex,
    required this.onRegion,
    required this.onSearch,
  });

  final Map<String, TextEditingController> fields;
  final String sex;
  final String region;
  final List<String> regions;
  final ValueChanged<String> onSex;
  final ValueChanged<String> onRegion;
  final VoidCallback? onSearch;
  final bool open;
  final VoidCallback onToggle;
  final bool flex;
  final bool contains;
  final ValueChanged<bool> onFlex;
  final ValueChanged<bool> onContains;

  @override
  Widget build(BuildContext context) {
    final b = context.brand;
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PressScale(
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Text('بحث متقدّم', style: t.textTheme.labelLarge),
                const SizedBox(width: 6),
                Text('تسعة حقول', style: t.textTheme.labelSmall),
                const Spacer(),
                AppIcon(open ? AppIconData.close : AppIconData.add, size: 18, color: b.mute),
              ],
            ),
          ),
        ),
        Divider(height: 1, color: b.line),
        AnimatedSize(
          duration: context.motionEnabled ? MotionSpecs.swap : Duration.zero,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: open
              ? Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Column(
                    children: [
                      _Field(label: 'رقم الهوية', hint: 'تسع خانات', numeric: true, controller: fields['ssn']),
                      _Field(label: 'الاسم الأول', hint: 'محمد', controller: fields['first']),
                      _Field(label: 'اسم الأب', hint: 'سمير', controller: fields['father']),
                      _Field(label: 'اسم الجد', hint: 'أحمد', controller: fields['grand']),
                      _Field(label: 'اسم العائلة', hint: 'أبو دقة', controller: fields['family']),
                      _Field(label: 'اسم الأم', hint: 'فاطمة', controller: fields['mother']),
                      _Field(
                          label: 'الجنس',
                          hint: 'الكل',
                          select: true,
                          options: const ['ذكر', 'أنثى'],
                          value: sex,
                          onSelect: onSex),
                      _Field(
                          label: 'المحافظة',
                          hint: 'الكل',
                          select: true,
                          options: regions,
                          value: region,
                          onSelect: onRegion),
                      _Field(label: 'تاريخ الميلاد', hint: 'يوم/شهر/سنة', numeric: true, controller: fields['birth']),
                      const SizedBox(height: 8),
                      _Switch(
                        value: flex,
                        onChanged: onFlex,
                        title: 'بحث مرن',
                        note: 'يتجاهل الهمزات والتشكيل وأشكال الألف',
                      ),
                      _Switch(
                        value: contains,
                        onChanged: onContains,
                        title: 'بحث موسّع',
                        note: 'يطابق أي جزء من الاسم — أبطأ',
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: onSearch,
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                        child: const Text('ابحث بهذه الحقول'),
                      ),
                    ],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.hint,
    this.numeric = false,
    this.select = false,
    this.controller,
    this.options = const [],
    this.value = '',
    this.onSelect,
  });

  final String label;
  final String hint;
  final bool numeric;
  final bool select;
  final TextEditingController? controller;
  final List<String> options;
  final String value;
  final ValueChanged<String>? onSelect;

  @override
  Widget build(BuildContext context) {
    final b = context.brand;
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 92,
            child: Text(label, style: t.textTheme.labelMedium?.copyWith(color: b.ink)),
          ),
          Expanded(
            child: select
                ? Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: b.card,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: b.line),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: value,
                        isExpanded: true,
                        icon: AppIcon(AppIconData.chevron, size: 16, color: b.mute),
                        style: t.textTheme.bodyMedium?.copyWith(color: b.ink),
                        items: [
                          DropdownMenuItem(value: '', child: Text(hint)),
                          for (final o in options) DropdownMenuItem(value: o, child: Text(o)),
                        ],
                        onChanged: (v) => onSelect?.call(v ?? ''),
                      ),
                    ),
                  )
                : TextField(
                    controller: controller,
                    keyboardType: numeric ? TextInputType.number : TextInputType.text,
                    autocorrect: false,
                    style: numeric
                        ? t.textTheme.bodyMedium?.copyWith(fontFeatures: AppTheme.tabularFigures)
                        : t.textTheme.bodyMedium,
                    decoration: InputDecoration(
                      hintText: hint,
                      hintStyle: t.textTheme.bodyMedium?.copyWith(color: b.mute),
                      filled: true,
                      fillColor: b.card,
                      constraints: const BoxConstraints(minHeight: 48),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: b.line),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: t.colorScheme.primary, width: 1.6),
                      ),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// ما يحدث عند اختيار الملف — ثلاث خطوات، تملأ الشاشة بما هو صحيح لا بحشو.
class _FirstRunSteps extends StatelessWidget {
  static const _steps = [
    ('اختر الملف', 'ملف واحد، أو كل الأجزاء المقسّمة معاً، أو ملف مضغوط ‎.gz — لا يُرفع لأي مكان'),
    ('يُجمَّع ويُفحص', 'تُوصل الأجزاء بترتيبها ويُتحقق أنها قاعدة السجل بجداولها وأعمدتها'),
    ('يُحضَّر على مراحل', 'الفهارس والأسماء والقرابة — إن انقطع يُستأنف من حيث توقف'),
  ];

  @override
  Widget build(BuildContext context) {
    final b = context.brand;
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('أول خطوة', style: t.textTheme.labelLarge),
        const SizedBox(height: 12),
        for (var i = 0; i < _steps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: b.accent.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${i + 1}',
                    style: t.textTheme.labelMedium
                        ?.copyWith(color: b.accent, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_steps[i].$1, style: t.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(_steps[i].$2, style: t.textTheme.labelSmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Switch extends StatelessWidget {
  const _Switch({required this.value, required this.onChanged, required this.title, required this.note});

  final bool value;
  final ValueChanged<bool> onChanged;
  final String title;
  final String note;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return SwitchListTile.adaptive(
      value: value,
      onChanged: onChanged,
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: t.textTheme.bodyMedium),
      subtitle: Text(note, style: t.textTheme.labelSmall),
    );
  }
}


/// النتائج: سطر قراءة البحث وعدده، ثم القائمة.
class _Results extends StatelessWidget {
  const _Results({required this.result, required this.controller});

  final SearchResult result;
  final RegistryController controller;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final r = result;
    if (r.error != null) return const SizedBox.shrink();
    if (r.people.isEmpty) {
      return EmptyState(
        title: 'لا نتائج',
        hint: r.reading.isEmpty
            ? 'جرّب كلمة أقل، أو افتح البحث المتقدّم.'
            : 'قُرئ كـ ${r.reading}. جرّب كلمة أقل، أو افتح البحث المتقدّم.',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          r.more
              ? 'أكثر من ${r.people.length} نتيجة — أضف اسم الأب أو العائلة للتضييق'
              : '${r.people.length} نتيجة',
          style: t.textTheme.labelLarge,
        ),
        if (r.reading.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(r.reading, style: t.textTheme.labelSmall),
        ],
        const SizedBox(height: 8),
        PeopleList(people: r.people, controller: controller, notes: controller.store.notedIds()),
      ],
    );
  }
}

/// آخر عمليات البحث — نقرة تعيدها.
class _Recent extends StatelessWidget {
  const _Recent({required this.items, required this.onTap});

  final List<String> items;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('بحثت مؤخراً عن', style: t.textTheme.labelLarge),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final q in items)
                ActionChip(
                  label: Text(q),
                  onPressed: () => onTap(q),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
