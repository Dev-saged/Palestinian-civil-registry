import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../data/prep_runner.dart';
import '../../data/registry_controller.dart';
import '../icons/app_icons.dart';
import '../motion/motion.dart';

/// تقدّم تجهيز القاعدة: كل المراحل ظاهرة، المكتمل بعلامة، الجاري بشريط
/// حقيقي ونسبة، والقادم باهت. عند الخطأ: السبب بلغة واضحة وزرّا استئناف/ملف آخر.
class ImportPanel extends StatelessWidget {
  const ImportPanel({super.key, required this.controller});

  final RegistryController controller;

  @override
  Widget build(BuildContext context) {
    final b = context.brand;
    final t = Theme.of(context);
    final c = controller;
    final failed = c.phase == RegistryPhase.failed;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(failed ? 'توقّف التجهيز' : 'تجهيز قاعدة السجل', style: t.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          failed
              ? 'ما أُنجز محفوظ، والاستئناف يبدأ من آخر دفعة مكتملة.'
              : 'يستمر في الخلفية حتى ينتهي، ولو خرجت من التطبيق أو أطفأت الشاشة. التقدّم ظاهر في الإشعار.',
          style: t.textTheme.bodySmall,
        ),
        const SizedBox(height: 20),
        for (var i = 0; i < prepStepCount; i++)
          _StepRow(
            index: i,
            label: prepStepLabel(i),
            state: i < c.step
                ? _S.done
                : i == c.step
                    ? (failed ? _S.failed : _S.active)
                    : _S.pending,
            fraction: i == c.step ? c.fraction : 0,
            detail: i == c.step ? c.detail : '',
          ),
        if (failed) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: b.danger.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(c.error ?? 'حدث خطأ غير معروف.',
                style: t.textTheme.bodyMedium?.copyWith(color: b.danger)),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () {
              Haptics.tick(context);
              c.resume();
            },
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            child: const Text('استأنف التجهيز'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: c.pick,
            style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            child: const Text('اختر ملفاً آخر'),
          ),
        ],
      ],
    );
  }
}

enum _S { done, active, failed, pending }

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.index,
    required this.label,
    required this.state,
    required this.fraction,
    required this.detail,
  });

  final int index;
  final String label;
  final _S state;
  final double fraction;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final b = context.brand;
    final t = Theme.of(context);
    final primary = t.colorScheme.primary;
    final current = state == _S.active || state == _S.failed;
    final tone = switch (state) {
      _S.done => primary,
      _S.active => primary,
      _S.failed => b.danger,
      _S.pending => b.mute,
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedContainer(
            duration: context.motionEnabled ? MotionSpecs.swap : Duration.zero,
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: state == _S.done ? primary : null,
              shape: BoxShape.circle,
              border: Border.all(color: tone.withValues(alpha: state == _S.pending ? 0.4 : 1), width: 1.6),
            ),
            child: state == _S.done
                ? AppIcon(AppIconData.check, size: 16, color: t.colorScheme.onPrimary)
                : Text('${index + 1}',
                    style: t.textTheme.labelMedium?.copyWith(color: tone, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(label,
                          style: t.textTheme.bodyLarge?.copyWith(
                            fontWeight: current ? FontWeight.w600 : FontWeight.w400,
                            color: state == _S.pending ? b.mute : null,
                          )),
                    ),
                    if (current)
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text('${(fraction * 100).floor()}%',
                            style: t.textTheme.labelLarge?.copyWith(
                                color: tone, fontFeatures: AppTheme.tabularFigures)),
                      ),
                  ],
                ),
                if (current) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: fraction.clamp(0.0, 1.0),
                      minHeight: 6,
                      color: tone,
                      backgroundColor: b.line,
                    ),
                  ),
                  if (detail.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(detail, style: t.textTheme.labelMedium),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
