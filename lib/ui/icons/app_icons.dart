import 'package:material_ui/material_ui.dart';

/// أيقونات مرسومة يدوياً على شبكة 24: نفس السمك والأطراف. الاتجاهية تنعكس في RTL.
enum AppIconData {
  home,
  list,
  settings,
  add,
  check,
  search,
  back,
  chevron,
  close,
  bell,
  download,
  star,
  kinship,
  stats,
  shield,
  tree,
  copy,
  more,
  share,
  filter,
  sort,
  users,
  idcard,
  history,
  refresh,
  columns,
}

class AppIcon extends StatelessWidget {
  const AppIcon(this.icon, {super.key, this.size = 24, this.color, this.semanticLabel});

  final AppIconData icon;
  final double size;
  final Color? color;
  final String? semanticLabel;

  static bool _directional(AppIconData i) => i == AppIconData.back || i == AppIconData.chevron;

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? Theme.of(context).colorScheme.onSurface;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    Widget paint = CustomPaint(size: Size.square(size), painter: _IconPainter(icon, c));
    if (rtl && _directional(icon)) {
      paint = Transform.flip(flipX: true, child: paint);
    }
    return Semantics(
      label: semanticLabel,
      image: true,
      excludeSemantics: semanticLabel != null,
      child: SizedBox.square(dimension: size, child: paint),
    );
  }
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.icon, this.color);

  final AppIconData icon;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    canvas.scale(s);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(_path(icon), p);
  }

  static Path _path(AppIconData i) {
    final path = Path();
    switch (i) {
      case AppIconData.home:
        path
          ..moveTo(4, 11)
          ..lineTo(12, 4)
          ..lineTo(20, 11)
          ..moveTo(6, 10)
          ..lineTo(6, 20)
          ..lineTo(18, 20)
          ..lineTo(18, 10)
          ..moveTo(10, 20)
          ..lineTo(10, 14)
          ..lineTo(14, 14)
          ..lineTo(14, 20);
      case AppIconData.list:
        path
          ..moveTo(9, 7)
          ..lineTo(20, 7)
          ..moveTo(9, 12)
          ..lineTo(20, 12)
          ..moveTo(9, 17)
          ..lineTo(20, 17)
          ..moveTo(4.5, 7)
          ..lineTo(5.5, 7)
          ..moveTo(4.5, 12)
          ..lineTo(5.5, 12)
          ..moveTo(4.5, 17)
          ..lineTo(5.5, 17);
      case AppIconData.settings:
        // ترس: حلقة خارجية + ثمانية أسنان قصيرة + محور. الأسنان الطويلة بلا حلقة
        // كانت تُقرأ شمساً لا ترساً.
        path
          ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 7.2))
          ..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 3.1))
          ..moveTo(12, 2.6)
          ..lineTo(12, 4.8)
          ..moveTo(12, 19.2)
          ..lineTo(12, 21.4)
          ..moveTo(2.6, 12)
          ..lineTo(4.8, 12)
          ..moveTo(19.2, 12)
          ..lineTo(21.4, 12)
          ..moveTo(5.35, 5.35)
          ..lineTo(6.9, 6.9)
          ..moveTo(17.1, 17.1)
          ..lineTo(18.65, 18.65)
          ..moveTo(5.35, 18.65)
          ..lineTo(6.9, 17.1)
          ..moveTo(17.1, 6.9)
          ..lineTo(18.65, 5.35);
      case AppIconData.add:
        path
          ..moveTo(12, 5)
          ..lineTo(12, 19)
          ..moveTo(5, 12)
          ..lineTo(19, 12);
      case AppIconData.check:
        path
          ..moveTo(5, 12.5)
          ..lineTo(10, 17.5)
          ..lineTo(19, 7);
      case AppIconData.search:
        path
          ..addOval(Rect.fromCircle(center: const Offset(11, 11), radius: 6.5))
          ..moveTo(16, 16)
          ..lineTo(20, 20);
      case AppIconData.star:
        path
          ..moveTo(12, 4)
          ..lineTo(14.35, 8.76)
          ..lineTo(19.6, 9.53)
          ..lineTo(15.8, 13.23)
          ..lineTo(16.7, 18.46)
          ..lineTo(12, 16)
          ..lineTo(7.3, 18.46)
          ..lineTo(8.2, 13.23)
          ..lineTo(4.4, 9.53)
          ..lineTo(9.65, 8.76)
          ..close();
      case AppIconData.kinship:
        path
          ..addOval(Rect.fromCircle(center: const Offset(7, 6.5), radius: 2.5))
          ..addOval(Rect.fromCircle(center: const Offset(17, 6.5), radius: 2.5))
          ..addOval(Rect.fromCircle(center: const Offset(12, 18), radius: 2.5))
          ..moveTo(7, 9)
          ..lineTo(7, 12)
          ..lineTo(17, 12)
          ..lineTo(17, 9)
          ..moveTo(12, 12)
          ..lineTo(12, 15.5);
      case AppIconData.stats:
        path
          ..moveTo(4, 20)
          ..lineTo(20, 20)
          ..moveTo(7, 20)
          ..lineTo(7, 14)
          ..moveTo(12, 20)
          ..lineTo(12, 8)
          ..moveTo(17, 20)
          ..lineTo(17, 11);
      case AppIconData.shield:
        path
          ..moveTo(12, 3.5)
          ..lineTo(19, 6.7)
          ..lineTo(19, 12)
          ..cubicTo(19, 15.6, 16.1, 18.6, 12, 19.5)
          ..cubicTo(7.9, 18.6, 5, 15.6, 5, 12)
          ..lineTo(5, 6.7)
          ..close()
          ..moveTo(9, 11.8)
          ..lineTo(11, 13.8)
          ..lineTo(15, 9.8);
      case AppIconData.tree:
        path
          ..moveTo(12, 3.5)
          ..lineTo(12, 7.5)
          ..moveTo(6, 11)
          ..lineTo(18, 11)
          ..moveTo(6, 11)
          ..lineTo(6, 14)
          ..moveTo(18, 11)
          ..lineTo(18, 14)
          ..moveTo(12, 7.5)
          ..lineTo(12, 11)
          ..addRect(const Rect.fromLTWH(9.5, 1.5, 5, 3))
          ..addRect(const Rect.fromLTWH(3.5, 14, 5, 3))
          ..addRect(const Rect.fromLTWH(15.5, 14, 5, 3));
      case AppIconData.back:
        path
          ..moveTo(20, 12)
          ..lineTo(5, 12)
          ..moveTo(11, 6)
          ..lineTo(5, 12)
          ..lineTo(11, 18);
      case AppIconData.chevron:
        path
          ..moveTo(9, 6)
          ..lineTo(15, 12)
          ..lineTo(9, 18);
      case AppIconData.close:
        path
          ..moveTo(6, 6)
          ..lineTo(18, 18)
          ..moveTo(18, 6)
          ..lineTo(6, 18);
      case AppIconData.bell:
        path
          ..moveTo(6, 16)
          ..lineTo(6, 11)
          ..cubicTo(6, 7.5, 8.5, 5, 12, 5)
          ..cubicTo(15.5, 5, 18, 7.5, 18, 11)
          ..lineTo(18, 16)
          ..lineTo(20, 18)
          ..lineTo(4, 18)
          ..close()
          ..moveTo(10, 20.5)
          ..lineTo(14, 20.5);
      case AppIconData.download:
        path
          ..moveTo(12, 4)
          ..lineTo(12, 15)
          ..moveTo(7, 10.5)
          ..lineTo(12, 15.5)
          ..lineTo(17, 10.5)
          ..moveTo(5, 20)
          ..lineTo(19, 20);
      case AppIconData.copy:
        path
          ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(8, 8, 11, 12), const Radius.circular(2)))
          ..moveTo(5, 15)
          ..lineTo(5, 6)
          ..quadraticBezierTo(5, 4, 7, 4)
          ..lineTo(14, 4);
      case AppIconData.history:
        // ساعة بسهم رجوع: عمليات سابقة.
        path
          ..addArc(const Rect.fromLTWH(4, 4, 16, 16), 3.6, 5.3)
          ..moveTo(4.6, 6.2)
          ..lineTo(5.2, 9.6)
          ..lineTo(8.6, 9.0)
          ..moveTo(12, 8)
          ..lineTo(12, 12)
          ..lineTo(15, 14);
      case AppIconData.refresh:
        // سهمان دائريان: أعد الحساب.
        path
          ..addArc(const Rect.fromLTWH(5, 5, 14, 14), -0.4, -2.6)
          ..moveTo(18.4, 4.6)
          ..lineTo(18.8, 8.6)
          ..lineTo(14.8, 8.4)
          ..addArc(const Rect.fromLTWH(5, 5, 14, 14), 2.74, -2.6)
          ..moveTo(5.6, 19.4)
          ..lineTo(5.2, 15.4)
          ..lineTo(9.2, 15.6);
      case AppIconData.columns:
        // إطار بثلاثة أعمدة.
        path
          ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(3.5, 4, 17, 16), const Radius.circular(2)))
          ..moveTo(9.5, 4)
          ..lineTo(9.5, 20)
          ..moveTo(15, 4)
          ..lineTo(15, 20);
      case AppIconData.more:
        for (final x in [6.0, 12.0, 18.0]) {
          path.addOval(Rect.fromCircle(center: Offset(x, 12), radius: 1.2));
        }
      case AppIconData.filter:
        path
          ..moveTo(4, 5)
          ..lineTo(20, 5)
          ..lineTo(14, 12.5)
          ..lineTo(14, 19)
          ..lineTo(10, 17)
          ..lineTo(10, 12.5)
          ..close();
      case AppIconData.sort:
        path
          ..moveTo(8, 4)
          ..lineTo(8, 20)
          ..moveTo(4.5, 7.5)
          ..lineTo(8, 4)
          ..lineTo(11.5, 7.5)
          ..moveTo(16, 20)
          ..lineTo(16, 4)
          ..moveTo(12.5, 16.5)
          ..lineTo(16, 20)
          ..lineTo(19.5, 16.5);
      case AppIconData.users:
        path
          ..addOval(Rect.fromCircle(center: const Offset(9, 8), radius: 3.2))
          ..moveTo(3.5, 19)
          ..cubicTo(3.5, 15.5, 6, 13.5, 9, 13.5)
          ..cubicTo(12, 13.5, 14.5, 15.5, 14.5, 19)
          ..addOval(Rect.fromCircle(center: const Offset(16.5, 8.5), radius: 2.6))
          ..moveTo(16.5, 13.5)
          ..cubicTo(19, 13.5, 20.5, 15.3, 20.5, 18);
      case AppIconData.idcard:
        path
          ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(3, 5, 18, 14), const Radius.circular(2.5)))
          ..addOval(Rect.fromCircle(center: const Offset(8.5, 11), radius: 2))
          ..moveTo(5.5, 16)
          ..cubicTo(6, 14.5, 7, 14, 8.5, 14)
          ..cubicTo(10, 14, 11, 14.5, 11.5, 16)
          ..moveTo(14, 10)
          ..lineTo(18, 10)
          ..moveTo(14, 13.5)
          ..lineTo(17, 13.5);
      case AppIconData.share:
        path
          ..addOval(Rect.fromCircle(center: const Offset(17, 6), radius: 2.4))
          ..addOval(Rect.fromCircle(center: const Offset(7, 12), radius: 2.4))
          ..addOval(Rect.fromCircle(center: const Offset(17, 18), radius: 2.4))
          ..moveTo(9.1, 10.9)
          ..lineTo(14.9, 7.1)
          ..moveTo(9.1, 13.1)
          ..lineTo(14.9, 16.9);
    }
    return path;
  }

  @override
  bool shouldRepaint(_IconPainter old) => old.icon != icon || old.color != color;
}
