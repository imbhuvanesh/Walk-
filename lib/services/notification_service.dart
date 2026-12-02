import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static const int _dailyReminderId = 2001;
  static const int _goalAchievedId = 2002;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    _configureLocalTimezone();

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);
    await _plugin.initialize(settings: initSettings);
    _initialized = true;
  }

  void _configureLocalTimezone() {
    final now = DateTime.now();
    for (final loc in tz.timeZoneDatabase.locations.values) {
      if (loc.currentTimeZone.offset == now.timeZoneOffset) {
        tz.setLocalLocation(loc);
        return;
      }
    }
    tz.setLocalLocation(tz.UTC);
  }

  Future<bool> hasPermission() async {
    final status = await Permission.notification.status;
    return status.isGranted;
  }

  Future<bool> requestPermission() async {
    final status = await Permission.notification.request();
    return status.isGranted;
  }

  Future<void> scheduleDailyReminder({
    required TimeOfDay time,
    required int dailyGoal,
  }) async {
    await initialize();
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    const androidDetails = AndroidNotificationDetails(
      'walk_pp_reminders',
      'Daily Reminders',
      channelDescription: 'Daily step goal reminder notifications',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    );

    await _plugin.zonedSchedule(
      id: _dailyReminderId,
      title: 'Keep moving with Walk++',
      body: 'Check your progress toward today\'s $dailyGoal step goal.',
      scheduledDate: scheduled,
      notificationDetails: const NotificationDetails(android: androidDetails),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> cancelDailyReminder() async {
    await initialize();
    await _plugin.cancel(id: _dailyReminderId);
  }

  Future<void> showGoalAchievedNotification(int steps, int goal) async {
    await initialize();
    if (!await hasPermission()) return;

    const androidDetails = AndroidNotificationDetails(
      'walk_pp_goals',
      'Goal Achievements',
      channelDescription: 'Notifications when you hit your daily step goal',
      importance: Importance.high,
      priority: Priority.high,
    );

    await _plugin.show(
      id: _goalAchievedId,
      title: 'Daily Step Goal Reached!',
      body: 'Awesome work — you passed $goal steps ($steps steps today).',
      notificationDetails: const NotificationDetails(android: androidDetails),
    );
  }
}
