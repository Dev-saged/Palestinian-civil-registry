import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../icons/app_icons.dart';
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
  const SearchScreen({super.key, this.hasDatabase = false});

  /// بلا قاعدة: الحقول تبقى ظاهرة ومفهومة، والزر الرئيسي معطّل بسبب مكتوب.
  final bool hasDatabase;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _smart = TextEditingController();
  bool _advanced = false;
  bool _flex = true;
  bool _contains = false;

  @override
  void dispose() {
    _smart.dispose();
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
    final b = context.brand;
    final t = Theme.of(context);
    final reading = _reading;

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
        StaggeredEntrance(
          index: 1,
          child: FilledButton(
            onPressed: widget.hasDatabase
                ? (_smart.text.trim().isEmpty ? null : () => Haptics.confirm(context))
                : () => Haptics.tick(context),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              textStyle: t.textTheme.titleMedium,
            ),
            child: Text(widget.hasDatabase ? 'ابحث' : 'اختر ملف قاعدة السجل'),
          ),
        ),
        if (!widget.hasDatabase) ...[
          const SizedBox(height: 28),
          StaggeredEntrance(index: 2, child: _FirstRunSteps()),
        ],
        const SizedBox(height: 24),
        StaggeredEntrance(
          index: 3,
          child: _AdvancedSection(
            open: _advanced,
            onToggle: () {
              Haptics.tick(context);
              setState(() => _advanced = !_advanced);
            },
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
  });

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
                      const _Field(label: 'رقم الهوية', hint: 'تسع خانات', numeric: true),
                      const _Field(label: 'الاسم الأول', hint: 'محمد'),
                      const _Field(label: 'اسم الأب', hint: 'سمير'),
                      const _Field(label: 'اسم الجد', hint: 'أحمد'),
                      const _Field(label: 'اسم العائلة', hint: 'أبو دقة'),
                      const _Field(label: 'اسم الأم', hint: 'فاطمة'),
                      const _Field(label: 'الجنس', hint: 'الكل', select: true),
                      const _Field(label: 'المحافظة', hint: 'الكل', select: true),
                      const _Field(label: 'تاريخ الميلاد', hint: 'يوم/شهر/سنة', numeric: true),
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
  const _Field({required this.label, required this.hint, this.numeric = false, this.select = false});

  final String label;
  final String hint;
  final bool numeric;
  final bool select;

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
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    decoration: BoxDecoration(
                      color: b.card,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: b.line),
                    ),
                    child: Row(
                      children: [
                        Expanded(child: Text(hint, style: t.textTheme.bodyMedium?.copyWith(color: b.mute))),
                        AppIcon(AppIconData.chevron, size: 16, color: b.mute),
                      ],
                    ),
                  )
                : TextField(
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
    ('اختر الملف', 'ملف SQLite من ذاكرة الهاتف — لا يُنسخ داخل التطبيق ولا يُرفع لأي مكان'),
    ('يُفحص', 'الجداول والأعمدة السبعة عشر، وعدد السجلات قبل أي تغيير'),
    ('يُفهرس', 'الفهارس وFTS5 مرة واحدة — يمكن قطعها وتُستأنف من نقطتها'),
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
