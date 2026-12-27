import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // قناة تستقبل بها الواجهة تقدّم التجهيز من خدمة الخلفية.
  FlutterForegroundTask.initCommunicationPort();
  runApp(const App());
}
