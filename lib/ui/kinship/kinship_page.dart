import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../data/queries.dart';
import '../../data/registry_controller.dart';
import '../../data/registry_repository.dart';
import '../common/people.dart';
import '../motion/staggered.dart';
import '../motion/motion.dart';

/// حاسبة القرابة (`h_kinship`): رقما هويتين ← صلة كل منهما بالآخر، والمسار عبر أقرب سلف مشترك.
class KinshipPage extends StatefulWidget {
  const KinshipPage({super.key, required this.controller, this.initialA = ''});

  final RegistryController controller;
  final String initialA;

  @override
  State<KinshipPage> createState() => _KinshipPageState();
}

class _KinshipPageState extends State<KinshipPage> {
  late final _a = TextEditingController(text: widget.initialA);
  final _b = TextEditingController();
  KinshipResult? _r;
  String? _err;
  bool _busy = false;

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  Future<void> _go() async {
    final a = _a.text.trim(), b = _b.text.trim();
    if (a.isEmpty || b.isEmpty) return;
    Haptics.confirm(context);
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      final r = await widget.controller.run(Q.kinship(a, b));
      setState(() {
        _r = r;
        _err = r == null ? 'أحد الرقمين غير موجود في السجل.' : null;
      });
    } catch (e) {
      setState(() => _err = 'تعذّر الحساب: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(TextEditingController c, String label) {
    final b = context.brand;
    return TextField(
      controller: c,
      keyboardType: TextInputType.number,
      onChanged: (_) => setState(() {}),
      textDirection: TextDirection.ltr,
      style: const TextStyle(fontFeatures: AppTheme.tabularFigures),
      decoration: InputDecoration(
        labelText: label,
        filled: true,
        fillColor: b.card,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    if (!widget.controller.hasDatabase) {
      return const EmptyState(
        title: 'حاسبة القرابة',
        hint: 'اختر شخصين ليظهر نوع الصلة بينهما ومسارها عبر أقرب سلف مشترك. اختر ملف القاعدة أولاً من شاشة البحث.',
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        StaggeredEntrance(index: 0, child: Text('حاسبة القرابة', style: t.textTheme.titleLarge)),
        const SizedBox(height: 4),
        Text('رقما هويتين، ويظهر ما يكون كل منهما للآخر حتى اثني عشر جيلاً.', style: t.textTheme.bodySmall),
        const SizedBox(height: 16),
        _field(_a, 'رقم هوية الأول'),
        const SizedBox(height: 10),
        _field(_b, 'رقم هوية الثاني'),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _busy || _a.text.trim().isEmpty || _b.text.trim().isEmpty ? null : _go,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          child: Text(_busy ? 'يحسب…' : 'احسب القرابة'),
        ),
        if (_err != null) ...[
          const SizedBox(height: 16),
          Text(_err!, style: t.textTheme.bodyMedium?.copyWith(color: context.brand.danger)),
        ],
        if (_r != null) ...[const SizedBox(height: 24), _Result(r: _r!, controller: widget.controller)],
      ],
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.r, required this.controller});
  final KinshipResult r;
  final RegistryController controller;

  @override
  Widget build(BuildContext context) {
    final b = context.brand;
    final t = Theme.of(context);
    final headline = r.same
        ? 'الرقمان لشخص واحد'
        : r.blood
            ? '${r.a.first} ${r.aIs} لـ${r.b.first}'
            : r.spouse
                ? 'زوجان، بلا صلة دم معروفة'
                : 'لا صلة دم في السجل حتى اثني عشر جيلاً';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: t.colorScheme.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(headline, style: t.textTheme.headlineSmall?.copyWith(color: t.colorScheme.primary)),
              if (r.blood) ...[
                const SizedBox(height: 6),
                Text('و${r.b.first} ${r.bIs} لـ${r.a.first}', style: t.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text('الدرجة: ${r.degree}${r.spouse ? ' — وهما زوجان أيضاً' : ''}', style: t.textTheme.bodySmall),
              ],
            ],
          ),
        ),
        if (r.path.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('المسار', style: t.textTheme.titleMedium),
          const SizedBox(height: 4),
          for (final (i, s) in r.path.indexed) ...[
            if (i > 0) Divider(height: 1, color: b.line),
            PersonRow(
              p: s.person,
              label: s.role == 'lca' ? 'السلف المشترك' : null,
              onTap: () => openPerson(context, controller, s.person.id),
            ),
          ],
        ],
      ],
    );
  }
}
