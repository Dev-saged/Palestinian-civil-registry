import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_theme.dart';
import '../config/brand_config.dart';
import '../ui/icons/app_icons.dart';
import '../ui/motion/motion.dart';
import '../ui/motion/press_scale.dart';
import '../ui/v35/kit.dart';
import 'update_checker.dart';
import 'update_manager.dart';

String _ltr(String s) => '\u2066$s\u2069';

String _mb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

/// شريط التحديث أعلى الشاشة: بطاقة زيتية بحدّ نحاسي، رقم الإصدار في شارة ذهبية،
/// وشريط تقدّم ذهبي أثناء التنزيل. الضغط عليه يفتح صفحة التحديث كاملة.
class UpdateBanner extends StatefulWidget {
  const UpdateBanner({super.key, this.manager});

  final UpdateManager? manager;

  @override
  State<UpdateBanner> createState() => _UpdateBannerState();
}

class _UpdateBannerState extends State<UpdateBanner> {
  late final UpdateManager _manager = widget.manager ?? UpdateManager();
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(onResume: _manager.resumed);
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _lifecycle;
    if (widget.manager == null) _manager.start();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    if (widget.manager == null) _manager.dispose();
    super.dispose();
  }

  void _close() {
    if (_manager.stage == UpdateStage.downloading) {
      _manager.cancel();
    } else {
      setState(() => _dismissed = true);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _manager,
        builder: (context, _) {
          // تنزيل بدأه المستخدم من الإعدادات يُظهر الشريط حتى لو أُخفي سابقاً.
          final busy = _manager.stage == UpdateStage.downloading || _manager.stage == UpdateStage.installing;
          final hide = (_dismissed && !busy) || _manager.stage == UpdateStage.idle;
          return AnimatedSize(
            duration: context.motionEnabled ? MotionSpecs.swap : Duration.zero,
            curve: MotionSpecs.enterCurve,
            child: hide ? const SizedBox(width: double.infinity) : _card(context),
          );
        },
      );

  Widget _card(BuildContext context) {
    final m = _manager;
    final version = _ltr(m.info?.version ?? '');
    final percent = (m.progress * 100).floor();
    final (title, hint, label, action) = switch (m.stage) {
      UpdateStage.downloading => (
          'يُنزَّل التحديث',
          m.totalBytes > 0 ? '${_ltr('${_mb(m.doneBytes)} / ${_mb(m.totalBytes)}')} ميجا' : 'جارٍ التنزيل…',
          null,
          null,
        ),
      UpdateStage.ready => ('التحديث جاهز للتثبيت', 'يُحذف ملف التنزيل بعد التثبيت', 'تثبيت', m.install),
      UpdateStage.permission => ('اسمح بالتثبيت مرة واحدة', 'فعّل الإذن ثم ارجع، ويكتمل وحده', 'السماح', m.openSettings),
      UpdateStage.installing => ('يُثبَّت التحديث', 'يُغلق التطبيق ويعود بالنسخة الجديدة', null, null),
      UpdateStage.failed => ('لم يكتمل التحديث', m.error, 'إعادة', m.download),
      _ => ('إصدار جديد متاح', 'اضغط لعرض الجديد فيه', 'تحديث', m.download),
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 2),
      child: Semantics(
        button: true,
        label: '$title، الإصدار ${m.info?.version ?? ''}',
        child: PressScale(
          onTap: () => showUpdateSheet(context, m),
          child: Container(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 6, 10),
            decoration: BoxDecoration(
              gradient: V35.headGradient,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: V35.brass.withValues(alpha: 0.85), width: 1.4),
              boxShadow: [BoxShadow(color: V35.teal900.withValues(alpha: 0.28), blurRadius: 18, offset: const Offset(0, 6))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    _Emblem(stage: m.stage, progress: m.progress),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: V35.parch, fontSize: 15, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              _VersionPill(version),
                              if (hint.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(hint,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                          color: V35.brassLight.withValues(alpha: 0.95),
                                          fontSize: 12.5,
                                          fontFeatures: AppTheme.tabularFigures)),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (label != null) ...[const SizedBox(width: 8), _GoldButton(label: label, onTap: action!, compact: true)],
                    if (m.stage != UpdateStage.installing)
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: IconButton(
                          tooltip: m.stage == UpdateStage.downloading ? 'إيقاف التنزيل' : 'إخفاء',
                          onPressed: _close,
                          icon: AppIcon(AppIconData.close, size: 18, color: V35.parch.withValues(alpha: 0.75)),
                        ),
                      ),
                  ],
                ),
                if (m.stage == UpdateStage.downloading) ...[
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: Row(
                      children: [
                        Expanded(child: GoldBar(value: m.progress, height: 7)),
                        const SizedBox(width: 10),
                        Mono('$percent%', size: 13, color: V35.brassLight, weight: FontWeight.w600),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// دائرة نحاسية بأيقونة الحالة؛ أثناء التنزيل تصير حلقة تقدّم.
class _Emblem extends StatelessWidget {
  const _Emblem({required this.stage, required this.progress});
  final UpdateStage stage;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final icon = switch (stage) {
      UpdateStage.ready || UpdateStage.installing => AppIconData.check,
      UpdateStage.failed => AppIconData.close,
      _ => AppIconData.download,
    };
    return SizedBox(
      width: 44,
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: V35.brassLight.withValues(alpha: 0.14),
              border: Border.all(color: V35.brassLight.withValues(alpha: 0.5)),
            ),
          ),
          if (stage == UpdateStage.downloading)
            SizedBox(
              width: 44,
              height: 44,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: progress),
                duration: context.motionEnabled ? const Duration(milliseconds: 260) : Duration.zero,
                builder: (_, val, _) => CircularProgressIndicator(
                  value: val == 0 ? null : val,
                  strokeWidth: 3,
                  color: V35.brassLight,
                  backgroundColor: Colors.transparent,
                ),
              ),
            ),
          AppIcon(icon, size: 20, color: V35.brassLight),
        ],
      ),
    );
  }
}

class _VersionPill extends StatelessWidget {
  const _VersionPill(this.version);
  final String version;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(gradient: V35.brassGradient, borderRadius: BorderRadius.circular(20)),
        child: Mono('v$version', size: 11.5, color: V35.onBrass, weight: FontWeight.w600),
      );
}

/// شريط تقدّم ذهبي ناعم (يتحرك بسلاسة، وغير محدد إن لم يُعرف الحجم).
class GoldBar extends StatelessWidget {
  const GoldBar({super.key, required this.value, this.height = 8, this.track});
  final double value;
  final double height;
  final Color? track;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: Container(
          height: height,
          color: track ?? Colors.white.withValues(alpha: 0.14),
          alignment: AlignmentDirectional.centerStart,
          child: value <= 0
              ? LinearProgressIndicator(minHeight: height, color: V35.brassLight, backgroundColor: Colors.transparent)
              : TweenAnimationBuilder<double>(
                  tween: Tween(end: value.clamp(0, 1)),
                  duration: context.motionEnabled ? const Duration(milliseconds: 260) : Duration.zero,
                  curve: Curves.easeOutCubic,
                  builder: (_, val, _) => FractionallySizedBox(
                    widthFactor: val,
                    child: Container(decoration: const BoxDecoration(gradient: V35.brassGradient)),
                  ),
                ),
        ),
      );
}

class _GoldButton extends StatelessWidget {
  const _GoldButton({required this.label, required this.onTap, this.compact = false, this.icon});
  final String label;
  final VoidCallback onTap;
  final bool compact;
  final AppIconData? icon;

  @override
  Widget build(BuildContext context) => PressScale(
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: compact ? 40 : 52),
          padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 20),
          decoration: BoxDecoration(
            gradient: V35.brassGradient,
            borderRadius: BorderRadius.circular(compact ? 11 : 14),
            boxShadow: [BoxShadow(color: V35.brassDeep.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 3))],
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[AppIcon(icon!, size: 18, color: V35.onBrass), const SizedBox(width: 8)],
              Text(label,
                  style: TextStyle(color: V35.onBrass, fontSize: compact ? 13.5 : 15.5, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      );
}

/// صفحة التحديث: رأس زيتي بالختم ورقم الإصدار، ما الجديد مقسّماً (الإضافات، المميزات،
/// الإصلاحات)، ولوحة تنزيل كبيرة بالنسبة والحجم، ثم زر الإجراء.
Future<void> showUpdateSheet(BuildContext context, UpdateManager m) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => FractionallySizedBox(heightFactor: 0.88, child: UpdateSheet(manager: m)),
    );

class UpdateSheet extends StatelessWidget {
  const UpdateSheet({super.key, required this.manager});
  final UpdateManager manager;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    return ListenableBuilder(
      listenable: manager,
      builder: (context, _) {
        final m = manager;
        final i = m.info;
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: Material(
            color: v.paper,
            child: Column(
              children: [
                _SheetHead(info: i),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                    children: [
                      if (i == null || i.notes.trim().isEmpty)
                        Text('تحسينات وإصلاحات في الأداء والاستقرار.', style: TextStyle(fontSize: 14, color: v.muted))
                      else
                        ..._notes(context, i.notes),
                    ],
                  ),
                ),
                _ActionPanel(m: m),
              ],
            ),
          ),
        );
      },
    );
  }

  /// يحوّل ملاحظات الإصدار (Markdown بسيط) إلى أقسام بأيقونات.
  List<Widget> _notes(BuildContext context, String md) {
    final v = context.v;
    final out = <Widget>[];
    for (final raw in md.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('# ')) continue;
      if (line.startsWith('## ')) {
        final t = line.substring(3).trim();
        final (icon, color) = t.contains('إصلاح')
            ? (AppIconData.check, v.accentText)
            : t.contains('ميز')
                ? (AppIconData.star, V35.brassDeep)
                : (AppIconData.add, v.accentText);
        out.add(Padding(
          padding: EdgeInsets.only(top: out.isEmpty ? 0 : 18, bottom: 8),
          child: Row(children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
              alignment: Alignment.center,
              child: AppIcon(icon, size: 17, color: color),
            ),
            const SizedBox(width: 10),
            Text(t, style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: v.textStrong)),
          ]),
        ));
      } else {
        final t = line.startsWith('- ') ? line.substring(2) : line;
        out.add(Padding(
          padding: const EdgeInsetsDirectional.only(start: 14, bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 9),
                child: Container(width: 5, height: 5, decoration: const BoxDecoration(color: V35.brass, shape: BoxShape.circle)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(t.replaceAll('**', ''), style: TextStyle(fontSize: 14, height: 1.65, color: v.ink)),
              ),
            ],
          ),
        ));
      }
    }
    return out;
  }
}

class _SheetHead extends StatelessWidget {
  const _SheetHead({required this.info});
  final UpdateInfo? info;

  @override
  Widget build(BuildContext context) {
    final cur = currentVersionName.isEmpty ? '' : currentVersionName;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
      decoration: const BoxDecoration(
        gradient: V35.headGradient,
        border: Border(bottom: BorderSide(color: V35.brass, width: 2)),
      ),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 5,
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(3)),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Seal(size: 58),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('تحديث ${BrandConfig.appName}',
                        style: const TextStyle(color: V35.parch, fontSize: 17, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (cur.isNotEmpty) ...[
                          Mono(cur, size: 14, color: V35.parch.withValues(alpha: 0.6)),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            // السهم نحو الإصدار الجديد (يساراً في العربية) دون انعكاس.
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: AppIcon(AppIconData.back, size: 14, color: V35.parch.withValues(alpha: 0.6)),
                            ),
                          ),
                        ],
                        Mono(info?.version ?? '—', size: 22, color: V35.brassLight, weight: FontWeight.w600),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 44,
                height: 44,
                child: IconButton(
                  tooltip: 'إغلاق',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: AppIcon(AppIconData.close, size: 20, color: V35.parch.withValues(alpha: 0.8)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionPanel extends StatelessWidget {
  const _ActionPanel({required this.m});
  final UpdateManager m;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    final percent = (m.progress * 100).floor();
    Widget primary(String label, VoidCallback on, AppIconData icon) =>
        SizedBox(width: double.infinity, child: _GoldButton(label: label, onTap: on, icon: icon));
    return Container(
      padding: EdgeInsets.fromLTRB(16, 14, 16, 14 + MediaQuery.paddingOf(context).bottom),
      decoration: BoxDecoration(color: v.card, border: Border(top: BorderSide(color: v.line))),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (m.stage == UpdateStage.downloading) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Mono('$percent%', size: 26, color: v.accentText, weight: FontWeight.w600),
                const Spacer(),
                if (m.totalBytes > 0)
                  Mono('${_mb(m.doneBytes)} / ${_mb(m.totalBytes)} MB', size: 13, color: v.muted),
              ],
            ),
            const SizedBox(height: 8),
            GoldBar(value: m.progress, height: 10, track: v.line),
            const SizedBox(height: 8),
            Text('يُكمل من حيث توقف إن انقطع الإنترنت.', style: TextStyle(fontSize: 12.5, color: v.muted)),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: m.cancel,
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              child: const Text('إيقاف التنزيل'),
            ),
          ] else if (m.stage == UpdateStage.installing)
            Text('يفتح مثبّت النظام… وافق على التثبيت ليعود التطبيق بالنسخة الجديدة.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: v.ink))
          else ...[
            if (m.stage == UpdateStage.failed) ...[
              Text(m.error, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.5, color: V35.danger)),
              const SizedBox(height: 10),
            ],
            if (m.stage == UpdateStage.permission)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text('أندرويد يطلب إذن «تثبيت تطبيقات غير معروفة» لهذا التطبيق مرة واحدة.',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 13.5, color: v.muted)),
              ),
            switch (m.stage) {
              UpdateStage.ready => primary('ثبّت الآن', m.install, AppIconData.check),
              UpdateStage.permission => primary('السماح بالتثبيت', m.openSettings, AppIconData.settings),
              UpdateStage.failed => primary('أعد المحاولة', m.download, AppIconData.download),
              _ => primary('حدّث الآن', m.download, AppIconData.download),
            },
            if (m.stage == UpdateStage.failed && (m.info?.apkUrl ?? '').isNotEmpty)
              TextButton(
                onPressed: () => launchUrl(Uri.parse(m.info!.apkUrl), mode: LaunchMode.externalApplication),
                style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                child: const Text('التنزيل من المتصفح'),
              )
            else
              TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48), foregroundColor: v.muted),
                child: const Text('لاحقاً'),
              ),
          ],
        ],
      ),
    );
  }
}

/// بطاقة «التحديثات» في الإعدادات: الإصدار الحالي، فحص يدوي، ونتيجة آخر فحص.
class UpdateSettingsCard extends StatelessWidget {
  const UpdateSettingsCard({super.key, required this.manager});
  final UpdateManager manager;

  static String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inSeconds < 45) return 'الآن';
    if (d.inMinutes < 60) return 'قبل ${d.inMinutes} دقيقة';
    if (d.inHours < 24) return 'قبل ${d.inHours} ساعة';
    return 'قبل ${d.inDays} يوم';
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: manager,
        builder: (context, _) {
          final v = context.v;
          final m = manager;
          final has = m.info != null && m.stage != UpdateStage.idle;
          final (Color c, AppIconData ic, String msg) = m.checking
              ? (v.muted, AppIconData.history, 'يفحص وجود إصدار أحدث…')
              : has
                  ? (V35.brassDeep, AppIconData.download, 'الإصدار ${_ltr(m.info!.version)} متاح')
                  : switch (m.lastResult) {
                      CheckResult.upToDate => (v.accentText, AppIconData.check, 'أنت على آخر إصدار'),
                      CheckResult.offline => (V35.danger, AppIconData.close, 'تعذّر الاتصال — تأكد من الإنترنت'),
                      _ => (v.muted, AppIconData.history, 'لم يُفحص بعد'),
                    };
          return V35Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const CardTitle('التحديثات', icon: AppIconData.download),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Text('الإصدار الحالي', style: TextStyle(fontSize: 13.5, color: v.muted)),
                    const Spacer(),
                    Mono(currentVersionName.isEmpty ? '—' : currentVersionName, size: 15, color: v.textStrong, weight: FontWeight.w600),
                    if (currentVersionCode > 0) ...[
                      const SizedBox(width: 6),
                      Mono('($currentVersionCode)', size: 12, color: v.muted),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      AppIcon(ic, size: 20, color: c),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(msg, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c)),
                            if (m.lastChecked != null && !m.checking)
                              Text('آخر فحص: ${_ago(m.lastChecked!)}', style: TextStyle(fontSize: 12, color: v.muted)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (m.stage == UpdateStage.downloading) ...[
                  const SizedBox(height: 12),
                  GoldBar(value: m.progress, height: 8, track: v.line),
                ],
                const SizedBox(height: 12),
                if (has)
                  _GoldButton(
                    label: m.stage == UpdateStage.downloading ? 'عرض التنزيل' : 'عرض التحديث',
                    icon: AppIconData.download,
                    onTap: () => showUpdateSheet(context, m),
                  )
                else
                  OutlinedButton(
                    onPressed: m.checking
                        ? null
                        : () async {
                            final r = await m.checkNow();
                            if (!context.mounted) return;
                            if (r == CheckResult.available) showUpdateSheet(context, m);
                          },
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      foregroundColor: v.accentText,
                      side: BorderSide(color: v.accentText.withValues(alpha: 0.5)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text(m.checking ? 'يفحص…' : 'افحص الآن',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  ),
              ],
            ),
          );
        },
      );
}
