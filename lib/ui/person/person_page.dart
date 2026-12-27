import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../data/export_service.dart';
import '../../data/queries.dart';
import '../../data/registry_controller.dart';
import '../../data/registry_repository.dart';
import '../common/people.dart';
import '../icons/app_icons.dart';
import '../kinship/kinship_page.dart';
import '../motion/motion.dart';
import '../motion/press_scale.dart';
import '../motion/staggered.dart';
import '../tree/tree_page.dart';
import '../v35/kit.dart';

/// بطاقة الشخص كما في v3.5: ورقة سفلية برأس زيتي (الاسم، الهوية، الجنس والحالة
/// والمحافظة، وأزرار: شجرة العائلة، قرابة، مفضلة، مشاركة، تصدير)، ثم «البطاقة
/// المدنية»، ثم «العلاقات الاجتماعية» مجمّعة. النقر على قريب يفتحه في نفس الورقة،
/// والرجوع يعيد السابق.
class PersonPage extends StatefulWidget {
  const PersonPage({super.key, required this.controller, required this.id});

  final RegistryController controller;
  final String id;

  @override
  State<PersonPage> createState() => _PersonPageState();
}

class _PersonPageState extends State<PersonPage> {
  late final List<String> _stack = [widget.id];
  late Future<PersonDetail?> _f;
  bool _fav = false;
  final _note = TextEditingController();
  bool _noteSaved = true;
  bool _exporting = false;
  final _scroll = ScrollController();
  // الرأس ينكمش عند النزول في البيانات ويعود عند القمة (بهامش يمنع الارتجاف).
  bool _compact = false;

  String get _id => _stack.last;
  RegistryController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _load();
    _scroll.addListener(_onScroll);
  }

  void _onScroll() {
    final o = _scroll.offset;
    if (!_compact && o > 56) {
      setState(() => _compact = true);
    } else if (_compact && o < 6) {
      setState(() => _compact = false);
    }
  }

  void _load() {
    _f = _c.run(Q.detail(_id));
    _fav = _c.store.isFavorite(_id);
    _note.text = _c.store.note(_id);
    _noteSaved = true;
  }

  void _open(String id) {
    Haptics.tick(context);
    setState(() {
      _stack.add(id);
      _load();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _compact = false;
  }

  void _back() => setState(() {
        _stack.removeLast();
        _load();
        _compact = false;
      });

  @override
  void dispose() {
    _note.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _export(PersonDetail d, String kind) async {
    setState(() => _exporting = true);
    try {
      switch (kind) {
        case 'copy':
          await Clipboard.setData(ClipboardData(text: ExportService.summary(d)));
          _toast('نُسخت البيانات');
          return;
        case 'text':
          await ExportService.shareText(ExportService.summary(d));
          return;
      }
      final path = kind == 'pdf'
          ? await ExportService.familyCard(d)
          : await ExportService.peopleCsv([
              d.person,
              ...d.of(RelGroup.spouses).map((r) => r.person),
              ...d.of(RelGroup.children).map((r) => r.person),
            ], 'عائلة-${d.person.id}');
      if (mounted) Haptics.confirm(context);
      _toast('حُفظ في ${path.split('/').reversed.take(3).toList().reversed.join(' / ')}');
      await ExportService.share(path);
    } catch (e) {
      _toast('تعذّر التصدير: $e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _toggleFav(Person p) {
    Haptics.confirm(context);
    setState(() => _fav = !_fav);
    _c.store.setFavorite(p.id, p.fullName, _fav);
    _toast(_fav ? 'أُضيف إلى المفضلة' : 'أُزيل من المفضلة');
  }

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    return PopScope(
      canPop: _stack.length <= 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Material(
        color: v.paper,
        child: FutureBuilder<PersonDetail?>(
          future: _f,
          builder: (context, snap) {
            final d = snap.data;
            final done = snap.connectionState == ConnectionState.done;
            return Column(
              children: [
                _Head(
                  compact: _compact,
                  person: d?.person,
                  fav: _fav,
                  canBack: _stack.length > 1,
                  exporting: _exporting,
                  onBack: _back,
                  onClose: () => Navigator.of(context).maybePop(),
                  onFav: d == null ? null : () => _toggleFav(d.person),
                  onTree: d == null
                      ? null
                      : () => Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => TreePage(controller: _c, id: d.person.id))),
                  onKin: d == null
                      ? null
                      : () => Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => KinshipPage(controller: _c, initialA: d.person.id, standalone: true))),
                  onShare: d == null ? null : () => _export(d, 'text'),
                  onExport: d == null ? null : (k) => _export(d, k),
                ),
                Expanded(
                  child: !done
                      ? const WorkingLine('يفتح السجل…')
                      : snap.hasError
                          ? EmptyState(
                              title: 'تعذّر فتح السجل',
                              hint: '${snap.error}',
                              action: 'أعد المحاولة',
                              onAction: () => setState(_load),
                            )
                          : d == null
                              ? const EmptyState(title: 'لا يوجد سجل بهذا الرقم', hint: 'ربما الرقم غير صحيح.')
                              : _body(context, d),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _body(BuildContext context, PersonDetail d) {
    final v = context.v;
    final p = d.person;
    var i = 0;
    return ListView(
      controller: _scroll,
      padding: EdgeInsets.fromLTRB(16, 16, 16, 28 + MediaQuery.paddingOf(context).bottom),
      children: [
        StaggeredEntrance(
          index: i++,
          child: V35Card(
            radius: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CardTitle('البطاقة المدنية', icon: AppIconData.idcard, color: V35.brassDeep),
                const SizedBox(height: 8),
                if (!idChecksumOk(p.id))
                  const Padding(
                    padding: EdgeInsets.only(bottom: 4),
                    child: Pill('رقم الهوية لا يمرّ خانة التحقق', color: V35.danger),
                  ),
                KvField('تاريخ الميلاد', p.birth, isMono: true),
                KvField('العمر', p.age == null ? '' : '${p.age} سنة${p.deceased ? ' عند الوفاة' : ''}'),
                if (p.deceased) KvField('تاريخ الوفاة', p.death, isMono: true),
                KvField('اسم الأم', p.mother),
                KvField('الحالة الاجتماعية', p.personal),
                KvField('مكان الميلاد', p.birthPlace),
                KvField('المحافظة', p.region),
                KvField('البلدة', p.city),
                KvField('الشارع', p.street),
                KvField('رقم المنزل', p.house, isMono: true),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        StaggeredEntrance(
          index: i++,
          child: CardTitle(
            'العلاقات الاجتماعية',
            icon: AppIconData.users,
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
              decoration: BoxDecoration(color: V35.teal800, borderRadius: BorderRadius.circular(20)),
              child: Mono('${d.relatives.length}', size: 13, color: Colors.white, weight: FontWeight.w600),
            ),
          ),
        ),
        if (d.relatives.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text('لا أقارب مسجّلون لهذا الشخص في القاعدة.', style: TextStyle(fontSize: 13, color: v.muted)),
          ),
        for (final g in RelGroup.values)
          if (d.of(g).isNotEmpty) ...[
            GroupTitle(g == RelGroup.children ? 'الأبناء والبنات' : g.label, d.of(g).length),
            for (final (k, r) in d.of(g).indexed)
              StaggeredEntrance(
                index: k,
                child: RelItem(p: r.person, label: r.label, onTap: () => _open(r.person.id)),
              ),
          ],
        const SizedBox(height: 18),
        V35Card(
          radius: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const CardTitle('ملاحظة خاصة', icon: AppIconData.list, sub: 'تُحفظ على هذا الهاتف فقط، ولا تغيّر القاعدة'),
              const SizedBox(height: 12),
              TextField(
                controller: _note,
                minLines: 2,
                maxLines: 6,
                onChanged: (_) => setState(() => _noteSaved = false),
                decoration: v35Input(context, 'مثلاً: راجع المكتب بتاريخ…'),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: _noteSaved
                      ? null
                      : () {
                          _c.store.setNote(p.id, _note.text);
                          Haptics.confirm(context);
                          setState(() => _noteSaved = true);
                        },
                  style: TextButton.styleFrom(minimumSize: const Size(120, 48), foregroundColor: context.v.accentText),
                  child: Text(_noteSaved ? 'محفوظة' : 'احفظ الملاحظة'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// رأس الورقة (`.drawer-head`).
class _Head extends StatelessWidget {
  const _Head({
    required this.compact,
    required this.person,
    required this.fav,
    required this.canBack,
    required this.exporting,
    required this.onBack,
    required this.onClose,
    required this.onFav,
    required this.onTree,
    required this.onKin,
    required this.onShare,
    required this.onExport,
  });

  final Person? person;
  final bool compact, fav, canBack, exporting;
  final VoidCallback onBack, onClose;
  final VoidCallback? onFav, onTree, onKin, onShare;
  final ValueChanged<String>? onExport;

  @override
  Widget build(BuildContext context) {
    final p = person;
    Widget chip(String k, String val, {Color? c}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
          ),
          child: Text.rich(
            TextSpan(children: [
              TextSpan(text: '$k: ', style: TextStyle(color: V35.parch.withValues(alpha: 0.75))),
              TextSpan(text: val, style: TextStyle(color: c ?? Colors.white, fontWeight: FontWeight.w700)),
            ]),
            style: const TextStyle(fontSize: 13),
          ),
        );
    final dur = context.motionEnabled ? MotionSpecs.swap : Duration.zero;
    Widget exportMenu(Widget child) => PopupMenuButton<String>(
          tooltip: 'تصدير',
          enabled: !exporting && onExport != null,
          onSelected: (k) => onExport?.call(k),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'pdf', child: Text('بطاقة العائلة PDF')),
            PopupMenuItem(value: 'csv', child: Text('العائلة إلى إكسل (CSV)')),
            PopupMenuItem(value: 'copy', child: Text('نسخ البيانات')),
          ],
          child: IgnorePointer(child: child),
        );
    Widget line(List<Widget> items) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (k, w) in items.indexed) ...[if (k > 0) const SizedBox(width: 8), w],
          ]),
        );
    return AnimatedContainer(
      duration: dur,
      curve: Curves.easeOutCubic,
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(18, 10, 18, compact ? 10 : 14),
      decoration: const BoxDecoration(
        gradient: V35.headGradient,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        border: Border(bottom: BorderSide(color: V35.brass, width: 2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(3)),
            ),
          ),
          SizedBox(height: compact ? 8 : 12),
          Row(
            crossAxisAlignment: compact ? CrossAxisAlignment.center : CrossAxisAlignment.start,
            children: [
              if (canBack) ...[
                Tooltip(
                  message: 'رجوع',
                  child: PressScale(
                    onTap: onBack,
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                      ),
                      alignment: Alignment.center,
                      child: const AppIcon(AppIconData.back, size: 18, color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedDefaultTextStyle(
                      duration: dur,
                      style: TextStyle(
                          color: V35.parch,
                          fontSize: compact ? 16.5 : 19.5,
                          fontWeight: FontWeight.w700,
                          height: 1.35,
                          fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily),
                      child: Text(p == null ? '—' : (p.fullName.isEmpty ? 'بلا اسم مسجّل' : p.fullName),
                          maxLines: compact ? 1 : 3, overflow: TextOverflow.ellipsis),
                    ),
                    SizedBox(height: compact ? 0 : 4),
                    Row(
                      children: [
                        Mono(p?.id ?? '—', size: 14.5, color: V35.brassLight),
                        if (p != null)
                          SizedBox(
                            width: 40,
                            height: 34,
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
                              icon: const AppIcon(AppIconData.copy, size: 17, color: V35.brassLight),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (compact && p != null) ...[
                _MiniBtn(fav ? 'أزل من المفضلة' : 'أضف إلى المفضلة', AppIconData.star, onFav, on: fav),
                const SizedBox(width: 6),
                PopupMenuButton<String>(
                  tooltip: 'المزيد',
                  onSelected: (k) => switch (k) {
                    'tree' => onTree?.call(),
                    'kin' => onKin?.call(),
                    'share' => onShare?.call(),
                    _ => onExport?.call(k),
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'tree', child: Text('شجرة العائلة')),
                    PopupMenuItem(value: 'kin', child: Text('حساب القرابة')),
                    PopupMenuItem(value: 'share', child: Text('مشاركة')),
                    PopupMenuDivider(),
                    PopupMenuItem(value: 'pdf', child: Text('بطاقة العائلة PDF')),
                    PopupMenuItem(value: 'csv', child: Text('العائلة إلى إكسل (CSV)')),
                    PopupMenuItem(value: 'copy', child: Text('نسخ البيانات')),
                  ],
                  child: const IgnorePointer(child: _MiniBtn('المزيد', AppIconData.more, null)),
                ),
                const SizedBox(width: 6),
              ],
              CloseX(onTap: onClose),
            ],
          ),
          ClipRect(
            child: AnimatedAlign(
              duration: dur,
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              heightFactor: compact || p == null ? 0 : 1,
              child: p == null
                  ? const SizedBox(width: double.infinity)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 10),
                        line([
                          if (p.sex.isNotEmpty) chip('الجنس', p.sex),
                          chip('الحالة', p.deceased ? 'متوفى' : 'حي',
                              c: p.deceased
                                  ? V35.parch.withValues(alpha: 0.8)
                                  : const Color.fromARGB(255, 143, 227, 207)),
                          if (p.region.isNotEmpty) chip('المحافظة', p.region),
                          if (p.age != null) chip('العمر', '${p.age}'),
                        ]),
                        const SizedBox(height: 10),
                        line([
                          _HeadBtn('شجرة العائلة', AppIconData.tree, onTree, strong: true),
                          _HeadBtn('قرابة', AppIconData.kinship, onKin),
                          _HeadBtn(fav ? 'في المفضلة' : 'مفضلة', AppIconData.star, onFav, on: fav),
                          _HeadBtn('مشاركة', AppIconData.share, onShare),
                          exportMenu(_HeadBtn(exporting ? 'يجهّز…' : 'تصدير', AppIconData.download, () {})),
                        ]),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// زر نحاسي شفاف في الرأس (`.dh-btn`)، والمفعّل منه ممتلئ (`.dh-btn.on`).
class _HeadBtn extends StatelessWidget {
  const _HeadBtn(this.label, this.icon, this.onTap, {this.on = false, this.strong = false});
  final String label;
  final AppIconData icon;
  final VoidCallback? onTap;
  final bool on, strong;

  @override
  Widget build(BuildContext context) {
    final fg = on ? V35.onBrass : V35.brassLight;
    return PressScale(
      onTap: onTap ?? () {},
      child: Container(
        constraints: const BoxConstraints(minHeight: 46),
        padding: const EdgeInsets.symmetric(horizontal: 13),
        decoration: BoxDecoration(
          color: on ? V35.brassLight : V35.brassLight.withValues(alpha: strong ? 0.2 : 0.14),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: on ? V35.brassDeep : V35.brassLight.withValues(alpha: strong ? 0.55 : 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(icon, size: 16, color: fg),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg)),
          ],
        ),
      ),
    );
  }
}

/// زر أيقونة صغير للرأس المنكمش (48×48 لمس، 40 مرئي).
class _MiniBtn extends StatelessWidget {
  const _MiniBtn(this.label, this.icon, this.onTap, {this.on = false});
  final String label;
  final AppIconData icon;
  final VoidCallback? onTap;
  final bool on;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: PressScale(
          onTap: onTap ?? () {},
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: on ? V35.brassLight : Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: on ? V35.brassDeep : Colors.white.withValues(alpha: 0.18)),
            ),
            alignment: Alignment.center,
            child: AppIcon(icon, size: 18, color: on ? V35.onBrass : V35.brassLight),
          ),
        ),
      ),
    );
  }
}
