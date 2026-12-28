import 'package:flutter/material.dart';
import 'package:my_boardgame_app/app.dart';
import 'package:my_boardgame_app/services/analytics_service.dart';
import 'package:my_boardgame_app/services/crash_reporting_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await CrashReportingService.initialize();
  await AnalyticsService.initialize();
  runApp(const MeepleShelfApp());
}
