import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:my_boardgame_app/app.dart';
import 'package:my_boardgame_app/services/analytics_service.dart';
import 'package:my_boardgame_app/services/crash_reporting_service.dart';
import 'package:my_boardgame_app/services/play_link_service.dart';
import 'package:my_boardgame_app/services/play_photo_picker.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(PlayPhotoPicker.recoverInterruptedSelection());
  await CrashReportingService.initialize();
  await AnalyticsService.initialize();
  runApp(MeepleShelfApp(playLinks: incomingPlayLinks()));
}
