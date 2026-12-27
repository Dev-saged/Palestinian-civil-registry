import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../config/app_theme.dart';

/// حدود النظام: لا يُرسم شيء تحت شريط الحالة ولا تحت أزرار/إيماءات التنقل.
/// لكل شريط حزام صلب، والشاشات تحته تأخذ MediaQuery بلا هوامش علوية/سفلية فلا تتضاعف.
/// يوضع مرة واحدة في MaterialApp.builder فيشمل الصفحات والأوراق والحوارات.
class SystemBarsFrame extends StatelessWidget {
  const SystemBarsFrame({super.key, required this.child});

  final Widget child;

  static const statusBand = V35.statusBand;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final v = context.v;
    final navBand = dark ? v.paper2 : v.card;
    final top = mq.padding.top;
    // مع لوحة المفاتيح تصير padding.bottom صفراً فيختفي الحزام ولا يتضاعف الهامش.
    final bottom = mq.padding.bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: statusBand,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: navBand,
        systemNavigationBarDividerColor: v.line,
        systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        systemNavigationBarContrastEnforced: false,
      ),
      child: ColoredBox(
        color: v.paper,
        child: Column(
          children: [
            Container(height: top, color: statusBand),
            Expanded(
              child: MediaQuery(
                data: mq
                    .removePadding(removeTop: true, removeBottom: true)
                    .removeViewPadding(removeTop: true, removeBottom: true),
                child: SafeArea(top: false, bottom: false, child: child),
              ),
            ),
            Container(
              height: bottom,
              decoration: BoxDecoration(
                color: navBand,
                border: bottom > 0 ? Border(top: BorderSide(color: v.line)) : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
