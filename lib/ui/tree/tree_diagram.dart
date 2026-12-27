import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../config/app_theme.dart';
import '../../data/export_service.dart';
import '../../data/registry_repository.dart';
import '../icons/app_icons.dart';
import '../motion/motion.dart';
import '../motion/press_scale.dart';
import '../v35/kit.dart';

/// عرض «مخطط» للشجرة كما في الأصل: بطاقات بلون الجنس، الأزواج تحت الاسم، خطوط منحنية
/// بين الأب وأبنائه بشارة «ابن/ابنة»، تكبير وتحريك، وطيّ الفرع من الدائرة أسفل البطاقة.
class TreeDiagram extends StatefulWidget {
  const TreeDiagram({
    super.key,
    required this.root,
    required this.focusId,
    required this.path,
    required this.open,
    required this.onToggle,
    required this.onOpen,
    this.title = 'شجرة',
  });

  /// اسم الملف عند التصدير (اسم العائلة).
  final String title;

  final TreeNode root;
  final String focusId;
  final Set<String> path;
  final Set<String> open;
  final ValueChanged<String> onToggle;
  final ValueChanged<String> onOpen;

  @override
  State<TreeDiagram> createState() => _TreeDiagramState();
}

class _Laid {
  _Laid(this.n, this.x, this.y, this.h);
  final TreeNode n;
  double x, y;
  final double h;
}

const _w = 190.0, _head = 34.0, _body = 26.0, _spouse = 28.0, _gapX = 22.0, _gapY = 64.0, _pad = 40.0;

class _TreeDiagramState extends State<TreeDiagram> {
  final _tc = TransformationController();
  Size _viewport = Size.zero;
  String? _centeredOn;
  final _canvasKey = GlobalKey();
  bool _exporting = false;

  /// يلتقط المخطط كاملاً (لا الجزء الظاهر فقط) ويحفظه صورة أو PDF ثم يشاركه.
  Future<void> _export(bool pdf) async {
    if (_exporting) return;
    setState(() => _exporting = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final b = _canvasKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      // أقصى ضلع 4000 بكسل، ولا أقل من دقة 2.
      final ratio = math.min(2.5, 4000 / math.max(b.size.width, b.size.height)).clamp(0.6, 2.5);
      final img = await b.toImage(pixelRatio: ratio);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final path = await ExportService.treeFile(data!.buffer.asUint8List(), img.width, img.height,
          widget.title.replaceAll(RegExp(r'[^\p{L}\p{N} _-]', unicode: true), '').trim(), pdf: pdf);
      img.dispose();
      messenger.showSnackBar(SnackBar(content: Text('حُفظت الشجرة في ${ExportService.folderName} / ${ExportService.trees}')));
      await ExportService.share(path);
    } catch (e) {
      messenger.showSnackBar(const SnackBar(content: Text('تعذّر تصدير الشجرة')));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  bool _isOpen(TreeNode n) => n.depth == 0 || widget.open.contains(n.person.id);

  double _h(TreeNode n) => _head + _body + n.spouses.length * _spouse + 8;

  /// تخطيط بسيط مرتب: كل ورقة خانة، والأب في منتصف أبنائه، والأجيال صفوف.
  (List<_Laid>, Size) _layout() {
    final out = <_Laid>[];
    final rowH = <int, double>{};
    void heights(TreeNode n) {
      rowH[n.depth] = math.max(rowH[n.depth] ?? 0, _h(n));
      if (_isOpen(n)) n.children.forEach(heights);
    }

    heights(widget.root);
    final rowY = <int, double>{};
    var y = _pad;
    for (var d = 0; rowH.containsKey(d); d++) {
      rowY[d] = y;
      y += rowH[d]! + _gapY;
    }
    var nextX = _pad;
    double place(TreeNode n) {
      final kids = _isOpen(n) ? n.children : const <TreeNode>[];
      double x;
      if (kids.isEmpty) {
        x = nextX;
        nextX += _w + _gapX;
      } else {
        final xs = kids.map(place).toList();
        x = (xs.first + xs.last) / 2;
      }
      out.add(_Laid(n, x, rowY[n.depth]!, _h(n)));
      return x;
    }

    place(widget.root);
    final width = math.max(nextX - _gapX + _pad, _w + _pad * 2);
    // RTL: أول الأبناء على اليمين.
    for (final l in out) {
      l.x = width - l.x - _w;
    }
    return (out, Size(width, y - _gapY + _pad));
  }

  void _center(List<_Laid> laid, Size canvas, {bool force = false}) {
    if (_viewport == Size.zero) return;
    if (!force && _centeredOn == widget.focusId) return;
    _centeredOn = widget.focusId;
    // شجرة صغيرة تُعرض كاملة؛ الكبيرة تبدأ عند الشخص.
    final fitScale = math.min(_viewport.width / canvas.width, _viewport.height / canvas.height);
    if (!force && fitScale >= 0.6) return _fit(canvas);
    final f = laid.where((l) => l.n.person.id == widget.focusId).firstOrNull ?? laid.last;
    const s = 0.9;
    final dx = _viewport.width / 2 - (f.x + _w / 2) * s;
    // ابدأ من أعلى الشجرة ما دام الشخص ظاهراً، وإلا ضعه في الثلث العلوي.
    final dy = (f.y + f.h) * s < _viewport.height - 140 ? 12.0 : _viewport.height / 3 - (f.y + f.h / 2) * s;
    _tc.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(s, s, 1, 1);
  }

  void _zoom(double k) {
    final c = Offset(_viewport.width / 2, _viewport.height / 2);
    final m = _tc.value.clone();
    final cur = m.getMaxScaleOnAxis();
    final next = (cur * k).clamp(0.25, 2.5);
    final f = next / cur;
    _tc.value = Matrix4.identity()
      ..translateByDouble(c.dx, c.dy, 0, 1)
      ..scaleByDouble(f, f, 1, 1)
      ..translateByDouble(-c.dx, -c.dy, 0, 1)
      ..multiply(m);
  }

  void _fit(Size canvas) {
    final s = math.min(_viewport.width / canvas.width, _viewport.height / canvas.height).clamp(0.25, 1.0);
    _tc.value = Matrix4.identity()
      ..translateByDouble((_viewport.width - canvas.width * s) / 2, 12, 0, 1)
      ..scaleByDouble(s, s, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    final (laid, canvas) = _layout();
    final byId = {for (final l in laid) l.n.person.id: l};
    return LayoutBuilder(builder: (context, box) {
      _viewport = box.biggest;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _center(laid, canvas);
      });
      return Stack(
        children: [
          Positioned.fill(
            child: Container(
              color: v.paper,
              child: InteractiveViewer(
                transformationController: _tc,
                constrained: false,
                minScale: 0.25,
                maxScale: 2.5,
                boundaryMargin: const EdgeInsets.all(400),
                child: RepaintBoundary(
                  key: _canvasKey,
                  child: Container(
                  width: canvas.width,
                  height: canvas.height,
                  color: v.paper,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: CustomPaint(painter: _Lines(laid, byId, _isOpen, v.lineStrong, V35.brass, widget.path)),
                      ),
                      for (final l in laid)
                        for (final c in _isOpen(l.n) ? l.n.children : const <TreeNode>[])
                          if (byId[c.person.id] case final cl?)
                            Positioned(
                              left: cl.x + _w / 2 - 20,
                              top: cl.y - _gapY / 2 - 10,
                              child: _Tag(c.person.female ? 'ابنة' : 'ابن'),
                            ),
                      for (final l in laid)
                        Positioned(
                          left: l.x,
                          top: l.y,
                          width: _w,
                          child: _Card(
                            n: l.n,
                            focus: l.n.person.id == widget.focusId,
                            onPath: widget.path.contains(l.n.person.id),
                            open: _isOpen(l.n),
                            onOpen: widget.onOpen,
                            onToggle: () => widget.onToggle(l.n.person.id),
                          ),
                        ),
                    ],
                  ),
                ),
                ),
              ),
            ),
          ),
          PositionedDirectional(
            end: 12,
            bottom: 16,
            child: Column(
              children: [
                _Fab(AppIconData.add, 'تكبير', () => _zoom(1.25)),
                const SizedBox(height: 10),
                _Fab(AppIconData.close, 'تصغير', () => _zoom(0.8), minus: true),
                const SizedBox(height: 10),
                _Fab(AppIconData.tree, 'عرض الشجرة كلها', () => _fit(canvas)),
                const SizedBox(height: 10),
                _Fab(AppIconData.idcard, 'الذهاب للشخص', () => _center(laid, canvas, force: true)),
                const SizedBox(height: 10),
                PopupMenuButton<bool>(
                  tooltip: 'تصدير الشجرة',
                  enabled: !_exporting,
                  onSelected: _export,
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: false, child: Text('صورة PNG')),
                    PopupMenuItem(value: true, child: Text('ملف PDF')),
                  ],
                  child: IgnorePointer(child: _Fab(AppIconData.download, _exporting ? 'يجهّز…' : 'تصدير', () {})),
                ),
              ],
            ),
          ),
          PositionedDirectional(
            start: 12,
            bottom: 16,
            child: PressScale(
              onTap: () => _legend(context),
              child: Container(
                height: 46,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: v.card,
                  borderRadius: BorderRadius.circular(23),
                  border: Border.all(color: v.lineStrong),
                  boxShadow: v.shadow,
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  AppIcon(AppIconData.list, size: 16, color: v.accentText),
                  const SizedBox(width: 8),
                  Text('دليل الألوان', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: v.ink)),
                ]),
              ),
            ),
          ),
        ],
      );
    });
  }

  void _legend(BuildContext context) {
    final v = context.v;
    Widget row(Color c, String t, {bool outline = false}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(children: [
            Container(
              width: 28,
              height: 18,
              decoration: BoxDecoration(
                color: outline ? null : c,
                borderRadius: BorderRadius.circular(5),
                border: outline ? Border.all(color: c, width: 2.5) : null,
              ),
            ),
            const SizedBox(width: 12),
            Text(t, style: TextStyle(fontSize: 14, color: v.ink)),
          ]),
        );
    showModalBottomSheet<void>(
      context: context,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CardTitle('دليل الألوان', icon: AppIconData.list),
            const SizedBox(height: 16),
            row(V35.male, 'ذكر'),
            row(V35.female, 'أنثى'),
            row(_deadHead, 'متوفى'),
            row(V35.brassLight, 'زوج / زوجة'),
            row(V35.teal600, 'الشخص الذي فتحت شجرته', outline: true),
            row(V35.brass, 'الطريق من الجدّ إلى الشخص', outline: true),
          ],
        ),
      ),
    );
  }
}

const _deadHead = V35.deadHead;

class _Lines extends CustomPainter {
  _Lines(this.laid, this.byId, this.isOpen, this.color, this.pathColor, this.path);
  final List<_Laid> laid;
  final Map<String, _Laid> byId;
  final bool Function(TreeNode) isOpen;
  final Color color, pathColor;
  final Set<String> path;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = color;
    final hp = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..color = pathColor;
    for (final l in laid) {
      if (!isOpen(l.n)) continue;
      final a = Offset(l.x + _w / 2, l.y + l.h);
      for (final c in l.n.children) {
        final cl = byId[c.person.id];
        if (cl == null) continue;
        final b = Offset(cl.x + _w / 2, cl.y);
        final midY = (a.dy + b.dy) / 2;
        final path0 = Path()
          ..moveTo(a.dx, a.dy)
          ..cubicTo(a.dx, midY, b.dx, midY, b.dx, b.dy);
        final hot = path.contains(l.n.person.id) && path.contains(c.person.id);
        canvas.drawPath(path0, hot ? hp : p);
      }
    }
  }

  @override
  bool shouldRepaint(_Lines old) => true;
}

class _Card extends StatelessWidget {
  const _Card({
    required this.n,
    required this.focus,
    required this.onPath,
    required this.open,
    required this.onOpen,
    required this.onToggle,
  });
  final TreeNode n;
  final bool focus, onPath, open;
  final ValueChanged<String> onOpen;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    final p = n.person;
    final head = p.deceased ? _deadHead : (p.female ? V35.female : V35.male);
    final borderC = focus ? V35.teal600 : (onPath ? V35.brass : v.lineStrong);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Semantics(
          button: true,
          label: p.fullName,
          child: GestureDetector(
            onTap: () => onOpen(p.id),
            child: Container(
              decoration: BoxDecoration(
                color: v.card,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: borderC, width: focus ? 3 : (onPath ? 2 : 1)),
                boxShadow: v.shadow,
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: _head,
                    color: head,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      p.fullName.isEmpty ? 'بلا اسم' : '${p.first} ${p.father} ${p.family}'.trim(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                  ),
                  SizedBox(
                    height: _body,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(children: [
                        Mono(p.id, size: 11.5, color: V35.brassDeep),
                        const Spacer(),
                        if (p.deceased) Text('متوفى', style: TextStyle(fontSize: 11, color: v.muted)),
                      ]),
                    ),
                  ),
                  for (final s in n.spouses)
                    GestureDetector(
                      onTap: () => onOpen(s.id),
                      child: Container(
                        height: _spouse - 4,
                        margin: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: V35.brassLight.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: V35.brass.withValues(alpha: 0.7)),
                        ),
                        child: Row(children: [
                          Text(s.female ? 'زوجة' : 'زوج', style: const TextStyle(fontSize: 10.5, color: V35.brassDeep)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text('${s.first} ${s.father} ${s.family}'.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: v.ink)),
                          ),
                        ]),
                      ),
                    ),
                  const SizedBox(height: 4),
                ],
              ),
            ),
          ),
        ),
        if (n.children.isNotEmpty && n.depth > 0)
          Positioned(
            bottom: -13,
            left: _w / 2 - 13,
            child: Tooltip(
              message: open ? 'اطوِ الفرع' : 'افتح الفرع (${n.children.length})',
              child: GestureDetector(
                onTap: onToggle,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: v.card,
                    shape: BoxShape.circle,
                    border: Border.all(color: V35.brass, width: 1.5),
                  ),
                  alignment: Alignment.center,
                  child: open
                      ? Container(width: 10, height: 2, color: V35.brassDeep)
                      : Mono('${n.children.length}', size: 10.5, color: V35.brassDeep, weight: FontWeight.w600),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.t);
  final String t;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    return Container(
      width: 40,
      height: 20,
      decoration: BoxDecoration(
        color: v.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: v.lineStrong),
      ),
      alignment: Alignment.center,
      child: Text(t, style: TextStyle(fontSize: 10.5, color: v.muted)),
    );
  }
}

class _Fab extends StatelessWidget {
  const _Fab(this.icon, this.label, this.onTap, {this.minus = false});
  final AppIconData icon;
  final String label;
  final VoidCallback onTap;
  final bool minus;

  @override
  Widget build(BuildContext context) {
    final v = context.v;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: PressScale(
          onTap: () {
            Haptics.tick(context);
            onTap();
          },
          child: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: v.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: v.lineStrong),
              boxShadow: v.shadow,
            ),
            alignment: Alignment.center,
            child: minus
                ? Container(width: 16, height: 2.2, color: v.ink)
                : AppIcon(icon, size: 20, color: v.ink),
          ),
        ),
      ),
    );
  }
}
