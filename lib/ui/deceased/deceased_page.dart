import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../data/export_service.dart';
import '../../data/queries.dart';
import '../../data/registry_controller.dart';
import '../../data/registry_repository.dart';
import '../common/people.dart';
import '../icons/app_icons.dart';
import '../motion/staggered.dart';
import '../v35/kit.dart';
import '../motion/motion.dart';

/// قسم المتوفين: تصفية بالعائلة والمحافظة والجنس وسنة الوفاة، وتصدير الكل أو عدد
/// محدد أو المعروض فقط إلى ملف إكسل (CSV).
class DeceasedPage extends StatefulWidget {
  const DeceasedPage({super.key, required this.controller});

  final RegistryController controller;

  @override
  State<DeceasedPage> createState() => _DeceasedPageState();
}

class _DeceasedPageState extends State<DeceasedPage> {
  final _family = TextEditingController();
  final _from = TextEditingController();
  final _to = TextEditingController();
  String _region = '';
  String _sex = '';
  List<String> _regions = const [];
  final _people = <Person>[];
  int? _count;
  bool _busy = false;
  bool _exporting = false;

  DeceasedFilter get _filter => DeceasedFilter(
        family: _family.text,
        region: _region,
        sex: _sex,
        fromYear: int.tryParse(_from.text.trim()),
        toYear: int.tryParse(_to.text.trim()),
      );

  @override
  void initState() {
    super.initState();
    widget.controller.run(Q.regions).then((r) {
      if (mounted) setState(() => _regions = r);
    }, onError: (_) {});
    // أول تحميل بعد أول إطار: _apply تلمس FocusScope وsetState.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _apply();
    });
  }

  @override
  void dispose() {
    _family.dispose();
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _people.clear();
      _count = null;
    });
    final f = _filter;
    final c = widget.controller;
    final results = await Future.wait([c.run(Q.deceasedCount(f)), c.run(Q.deceased(f, 0))]);
    if (!mounted) return;
    setState(() {
      _count = results[0] as int;
      _people.addAll(results[1] as List<Person>);
      _busy = false;
    });
  }

  Future<void> _more() async {
    setState(() => _busy = true);
    final got = await widget.controller.run(Q.deceased(_filter, _people.length));
    if (!mounted) return;
    setState(() {
      _people.addAll(got);
      _busy = false;
    });
  }

  Future<void> _export(int max) async {
    setState(() => _exporting = true);
    try {
      final path = await ExportService.tempPath('المتوفون-${ExportService.stamp()}.csv', ExportService.deceased);
      final n = await widget.controller.runHeavy(Q.deceasedCsv(_filter, path, max));
      if (mounted) {
        Haptics.confirm(context);
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$n سجلاً — حُفظ في ${ExportService.folderName} / ${ExportService.deceased}')));
      }
      await ExportService.share(path, text: '$n سجلاً');
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تعذّر التصدير: $e')));
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportShown() async {
    setState(() => _exporting = true);
    try {
      await ExportService.share(await ExportService.peopleCsv(_people, 'المتوفون-المعروض', ExportService.deceased));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _askCount() async {
    final ctrl = TextEditingController(text: '1000');
    final n = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('كم سجلاً؟'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          textDirection: TextDirection.ltr,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text.trim())),
            child: const Text('صدّر'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (n != null && n > 0) await _export(n);
  }

  InputDecoration _dec(String label) => v35Input(context, '', label: label).copyWith(hintText: null);

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = widget.controller;
    return Scaffold(
      backgroundColor: context.v.paper,
      body: Column(children: [
        SectionHead(
          title: 'قسم المتوفين',
          sub: _count == null ? 'تصفية وتصدير' : '${fmtNum(_count!)} متوفى بهذه الشروط',
          onClose: () => Navigator.of(context).maybePop(),
          bottom: Align(
            alignment: AlignmentDirectional.centerStart,
            child: PopupMenuButton<String>(
            tooltip: 'تصدير',
            enabled: !_exporting && (_count ?? 0) > 0,
            onSelected: (v) => switch (v) {
              'all' => _export(0),
              'count' => _askCount(),
              _ => _exportShown(),
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'all', child: Text('تصدير الكل (${fmtNum(_count ?? 0)})')),
              const PopupMenuItem(value: 'count', child: Text('تصدير عدد محدد')),
              PopupMenuItem(value: 'shown', child: Text('تصدير المعروض (${_people.length})')),
            ],
            child: IgnorePointer(
              child: ToolButton(onTap: () {}, label: _exporting ? 'يصدّر…' : 'تصدير', icon: AppIconData.download, primary: true),
            ),
          ),
          ),
        ),
        Expanded(child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          StaggeredEntrance(
            index: 0,
            child: TextField(controller: _family, decoration: _dec('العائلة'), onSubmitted: (_) => _apply()),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  icon: RotatedBox(quarterTurns: 3, child: AppIcon(AppIconData.chevron, size: 16, color: context.v.muted)),
                  initialValue: _region,
                  isExpanded: true,
                  decoration: _dec('المحافظة'),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('الكل')),
                    for (final r in _regions) DropdownMenuItem(value: r, child: Text(r)),
                  ],
                  onChanged: (v) => setState(() => _region = v ?? ''),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  icon: RotatedBox(quarterTurns: 3, child: AppIcon(AppIconData.chevron, size: 16, color: context.v.muted)),
                  initialValue: _sex,
                  decoration: _dec('الجنس'),
                  items: const [
                    DropdownMenuItem(value: '', child: Text('الكل')),
                    DropdownMenuItem(value: 'ذكر', child: Text('ذكر')),
                    DropdownMenuItem(value: 'أنثى', child: Text('أنثى')),
                  ],
                  onChanged: (v) => setState(() => _sex = v ?? ''),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _from,
                  keyboardType: TextInputType.number,
                  decoration: _dec('وفاة من سنة'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _to,
                  keyboardType: TextInputType.number,
                  decoration: _dec('إلى سنة'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _apply,
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            child: const Text('اعرض'),
          ),
          const SizedBox(height: 20),
          if (_count != null)
            Text('${fmtNum(_count!)} متوفى بهذه الشروط', style: t.textTheme.titleMedium),
          const SizedBox(height: 8),
          PeopleList(people: _people, controller: c),
          if (_busy) const WorkingLine('يحمّل…'),
          if (!_busy && _count != null && _people.length < _count!)
            TextButton(
              onPressed: _more,
              style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: const Text('حمّل مئة أخرى'),
            ),
          if (!_busy && _count == 0)
            const EmptyState(title: 'لا متوفين بهذه الشروط', hint: 'وسّع الشروط أو امسح العائلة.'),
        ],
      )),
      ]),
    );
  }
}
