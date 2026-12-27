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
import '../motion/staggered.dart';
import '../tree/tree_page.dart';

/// بطاقة الشخص: الهوية والبيانات، ثم الأقارب مجمّعين (الوالدان، الزوج/ة، الأبناء،
/// الإخوة، القرابة الممتدة)، وملاحظة خاصة، وتصدير بطاقة العائلة.
class PersonPage extends StatefulWidget {
  const PersonPage({super.key, required this.controller, required this.id});

  final RegistryController controller;
  final String id;

  @override
  State<PersonPage> createState() => _PersonPageState();
}

class _PersonPageState extends State<PersonPage> {
  late Future<PersonDetail?> _f = widget.controller.run(Q.detail(widget.id));
  late bool _fav = widget.controller.store.isFavorite(widget.id);
  late final _note = TextEditingController(text: widget.controller.store.note(widget.id));
  bool _noteSaved = true;
  bool _exporting = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _export(PersonDetail d, bool pdf) async {
    setState(() => _exporting = true);
    try {
      final path = pdf
          ? await ExportService.familyCard(d)
          : await ExportService.peopleCsv(
              [d.person, ...d.of(RelGroup.spouses).map((r) => r.person), ...d.of(RelGroup.children).map((r) => r.person)],
              'عائلة-${d.person.id}');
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
    widget.controller.store.setFavorite(p.id, p.fullName, _fav);
    _toast(_fav ? 'أُضيف إلى المفضلة' : 'أُزيل من المفضلة');
  }

  @override
  Widget build(BuildContext context) {
    final b = context.brand;
    final t = Theme.of(context);
    return FutureBuilder<PersonDetail?>(
      future: _f,
      builder: (context, snap) {
        final d = snap.data;
        return Scaffold(
          appBar: AppBar(
            title: const Text('بطاقة الشخص'),
            actions: [
              if (d != null) ...[
                IconButton(
                  tooltip: _fav ? 'إزالة من المفضلة' : 'إضافة إلى المفضلة',
                  onPressed: () => _toggleFav(d.person),
                  icon: AppIcon(AppIconData.star, color: _fav ? b.accent : null),
                ),
                PopupMenuButton<String>(
                  tooltip: 'المزيد',
                  icon: const AppIcon(AppIconData.more),
                  onSelected: (v) async {
                    switch (v) {
                      case 'copy':
                        await Clipboard.setData(ClipboardData(text: ExportService.summary(d)));
                        _toast('نُسخت البيانات');
                      case 'share':
                        await ExportService.shareText(ExportService.summary(d));
                      case 'csv':
                        await _export(d, false);
                      case 'kin':
                        if (context.mounted) {
                          Navigator.of(context).push(MaterialPageRoute<void>(
                              builder: (_) => Scaffold(
                                    appBar: AppBar(title: const Text('حاسبة القرابة')),
                                    body: KinshipPage(controller: widget.controller, initialA: d.person.id),
                                  )));
                        }
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'copy', child: Text('نسخ البيانات')),
                    PopupMenuItem(value: 'share', child: Text('مشاركة كنص')),
                    PopupMenuItem(value: 'csv', child: Text('العائلة إلى إكسل (CSV)')),
                    PopupMenuItem(value: 'kin', child: Text('القرابة مع شخص آخر')),
                  ],
                ),
              ],
            ],
          ),
          body: switch (snap.connectionState) {
            ConnectionState.done when snap.hasError => EmptyState(
                title: 'تعذّر فتح السجل',
                hint: '${snap.error}',
                action: 'أعد المحاولة',
                onAction: () => setState(() => _f = widget.controller.run(Q.detail(widget.id))),
              ),
            ConnectionState.done when d == null =>
              const EmptyState(title: 'لا يوجد سجل بهذا الرقم', hint: 'ربما حُذف أو الرقم غير صحيح.'),
            ConnectionState.done => _body(context, d!, b, t),
            _ => const WorkingLine('يفتح السجل…'),
          },
        );
      },
    );
  }

  Widget _body(BuildContext context, PersonDetail d, BrandColors b, ThemeData t) {
    final p = d.person;
    final facts = <(String, String)>[
      ('اسم الأم', p.mother),
      ('الجنس', p.sex),
      ('تاريخ الميلاد', p.birth),
      ('العمر', p.age == null ? '' : '${p.age} سنة${p.deceased ? ' عند الوفاة' : ''}'),
      if (p.deceased) ('تاريخ الوفاة', p.death),
      ('المحافظة', p.region),
      ('المدينة', p.city),
      ('الشارع', p.street),
      ('رقم المنزل', p.house),
    ].where((f) => f.$2.isNotEmpty).toList();
    var i = 0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        StaggeredEntrance(
          index: i++,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (p.deceased)
                    Container(
                      margin: const EdgeInsetsDirectional.only(end: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                          border: Border.all(color: b.mute), borderRadius: BorderRadius.circular(6)),
                      child: Text('متوفى', style: t.textTheme.labelSmall),
                    ),
                  if (!idChecksumOk(p.id))
                    Text('خانة التحقق لا تطابق', style: t.textTheme.labelSmall?.copyWith(color: b.danger)),
                ],
              ),
              const SizedBox(height: 6),
              Text(p.fullName.isEmpty ? 'بلا اسم مسجّل' : p.fullName, style: t.textTheme.headlineSmall),
              const SizedBox(height: 6),
              Row(
                children: [
                  LtrNumber(p.id, style: t.textTheme.titleLarge?.copyWith(color: t.colorScheme.primary)),
                  IconButton(
                    tooltip: 'نسخ رقم الهوية',
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: p.id));
                      if (mounted) Haptics.tick(context);
                      _toast('نُسخ رقم الهوية');
                    },
                    icon: AppIcon(AppIconData.copy, size: 20, color: b.mute),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        StaggeredEntrance(
          index: i++,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: b.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: b.line),
            ),
            child: Column(
              children: [
                for (var k = 0; k < facts.length; k++) ...[
                  if (k > 0) Divider(height: 1, color: b.line),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(width: 110, child: Text(facts[k].$1, style: t.textTheme.bodySmall)),
                        Expanded(
                          child: Text(facts[k].$2,
                              style: t.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        StaggeredEntrance(
          index: i++,
          child: FilledButton(
            onPressed: _exporting ? null : () => _export(d, true),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            child: Text(_exporting ? 'يجهّز الملف…' : 'بطاقة العائلة PDF'),
          ),
        ),
        const SizedBox(height: 8),
        StaggeredEntrance(
          index: i++,
          child: OutlinedButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => TreePage(controller: widget.controller, id: p.id))),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            child: const Text('شجرة العائلة'),
          ),
        ),
        for (final g in RelGroup.values)
          if (d.of(g).isNotEmpty) ...[
            const SizedBox(height: 28),
            Row(
              children: [
                Text(g.label, style: t.textTheme.titleMedium),
                const SizedBox(width: 8),
                LtrNumber('${d.of(g).length}', style: t.textTheme.labelMedium),
              ],
            ),
            const SizedBox(height: 4),
            for (final (k, r) in d.of(g).indexed) ...[
              if (k > 0) Divider(height: 1, color: b.line),
              PersonRow(
                p: r.person,
                label: r.label,
                onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => PersonPage(controller: widget.controller, id: r.person.id))),
              ),
            ],
          ],
        if (d.relatives.isEmpty) ...[
          const SizedBox(height: 24),
          Text('لا أقارب مسجّلون لهذا الشخص في القاعدة.', style: t.textTheme.bodySmall),
        ],
        const SizedBox(height: 28),
        Text('ملاحظة خاصة', style: t.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text('تُحفظ على هذا الهاتف فقط، ولا تُغيّر القاعدة.', style: t.textTheme.bodySmall),
        const SizedBox(height: 8),
        TextField(
          controller: _note,
          minLines: 2,
          maxLines: 6,
          onChanged: (_) => setState(() => _noteSaved = false),
          decoration: InputDecoration(
            hintText: 'مثلاً: راجع المكتب بتاريخ…',
            filled: true,
            fillColor: b.card,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: TextButton(
            onPressed: _noteSaved
                ? null
                : () {
                    widget.controller.store.setNote(p.id, _note.text);
                    Haptics.confirm(context);
                    setState(() => _noteSaved = true);
                  },
            style: TextButton.styleFrom(minimumSize: const Size(120, 48)),
            child: Text(_noteSaved ? 'محفوظة' : 'احفظ الملاحظة'),
          ),
        ),
      ],
    );
  }
}
