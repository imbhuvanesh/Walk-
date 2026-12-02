import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'app/app.dart';
import 'providers/activity_provider.dart';
import 'providers/settings_provider.dart';
import 'services/export_service.dart';
import 'services/notification_service.dart';
import 'services/step_service.dart';
import 'services/storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final storageService = StorageService();
  final stepService = StepService();
  final notificationService = NotificationService();
  final exportService = ExportService(storageService);

  final settingsProvider = SettingsProvider(stepService, notificationService);
  await settingsProvider.load();
  await notificationService.initialize();

  final activityProvider = ActivityProvider(
    storageService,
    stepService,
    notificationService,
    settingsProvider,
  );
  await activityProvider.initialize();

  runApp(
    MultiProvider(
      providers: [
        Provider.value(value: storageService),
        Provider.value(value: stepService),
        Provider.value(value: notificationService),
        Provider.value(value: exportService),
        ChangeNotifierProvider.value(value: settingsProvider),
        ChangeNotifierProxyProvider<SettingsProvider, ActivityProvider>(
          create: (_) => activityProvider,
          update: (_, settings, activity) {
            activity?.updateSettings(settings);
            return activity ?? activityProvider;
          },
        ),
      ],
      child: const WalkApp(),
    ),
  );
}
