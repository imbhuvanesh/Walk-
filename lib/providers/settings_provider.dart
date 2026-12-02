import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/daily_activity.dart';
import '../services/notification_service.dart';
import '../services/step_service.dart';

class SettingsProvider extends ChangeNotifier {
  static const _kDailyGoal = 'daily_goal';
  static const _kStrideLengthCm = 'stride_length_cm';
  static const _kDistanceUnit = 'distance_unit';
  static const _kThemeMode = 'theme_mode';
  static const _kDailyReminderEnabled = 'daily_reminder_enabled';
  static const _kReminderHour = 'reminder_hour';
  static const _kReminderMinute = 'reminder_minute';
  static const _kGoalNotificationEnabled = 'goal_notification_enabled';
  static const _kBackgroundTrackingEnabled = 'background_tracking_enabled';
  static const _kLastGoalNotifiedDate = 'last_goal_notified_date';
  static const _kOnboardingCompleted = 'onboarding_completed';

  final StepService _stepService;
  final NotificationService _notificationService;

  SharedPreferences? _prefs;

  int _dailyGoal = 10000;
  double _strideLengthCm = 76.0;
  DistanceUnit _distanceUnit = DistanceUnit.miles;
  ThemeMode _themeMode = ThemeMode.light;
  bool _dailyReminderEnabled = false;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 20, minute: 0);
  bool _goalNotificationEnabled = true;
  bool _backgroundTrackingEnabled = false;
  String? _lastGoalNotifiedDate;
  bool _hasCompletedOnboarding = false;
  bool _loaded = false;

  SettingsProvider(this._stepService, this._notificationService);

  int get dailyGoal => _dailyGoal;
  double get strideLengthCm => _strideLengthCm;
  DistanceUnit get distanceUnit => _distanceUnit;
  ThemeMode get themeMode => _themeMode;
  bool get dailyReminderEnabled => _dailyReminderEnabled;
  TimeOfDay get reminderTime => _reminderTime;
  bool get goalNotificationEnabled => _goalNotificationEnabled;
  bool get backgroundTrackingEnabled => _backgroundTrackingEnabled;
  String? get lastGoalNotifiedDate => _lastGoalNotifiedDate;
  bool get hasCompletedOnboarding => _hasCompletedOnboarding;
  bool get loaded => _loaded;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    _dailyGoal = (_prefs!.getInt(_kDailyGoal) ?? 10000).clamp(500, 50000);
    // Use standard default stride length and reminders for everyone
    _strideLengthCm = 76.0;
    await _prefs!.remove(_kStrideLengthCm);
    final unitStr = _prefs!.getString(_kDistanceUnit) ?? 'miles';
    _distanceUnit =
        unitStr == 'kilometers' ? DistanceUnit.kilometers : DistanceUnit.miles;
    final themeStr = _prefs!.getString(_kThemeMode) ?? 'light';
    _themeMode = switch (themeStr) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
    _dailyReminderEnabled = false;
    await _prefs!.remove(_kDailyReminderEnabled);
    await _notificationService.cancelDailyReminder();
    _reminderTime = const TimeOfDay(hour: 20, minute: 0);
    _goalNotificationEnabled =
        _prefs!.getBool(_kGoalNotificationEnabled) ?? true;
    _backgroundTrackingEnabled =
        _prefs!.getBool(_kBackgroundTrackingEnabled) ?? false;
    _lastGoalNotifiedDate = _prefs!.getString(_kLastGoalNotifiedDate);
    _hasCompletedOnboarding = _prefs!.getBool(_kOnboardingCompleted) ?? false;
    _loaded = true;
    notifyListeners();
  }

  Future<void> setOnboardingCompleted(bool completed) async {
    _hasCompletedOnboarding = completed;
    await _prefs?.setBool(_kOnboardingCompleted, completed);
    notifyListeners();
  }

  Future<void> setDailyGoal(int goal) async {
    _dailyGoal = goal.clamp(500, 50000);
    await _prefs?.setInt(_kDailyGoal, _dailyGoal);
    await _stepService.updateDailyGoal(_dailyGoal);
    notifyListeners();
  }

  Future<void> setStrideLengthCm(double cm) async {
    _strideLengthCm = cm.clamp(40.0, 130.0);
    await _prefs?.setDouble(_kStrideLengthCm, _strideLengthCm);
    notifyListeners();
  }

  Future<void> setDistanceUnit(DistanceUnit unit) async {
    _distanceUnit = unit;
    await _prefs?.setString(_kDistanceUnit, unit.name);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await _prefs?.setString(_kThemeMode, mode.name);
    notifyListeners();
  }

  Future<bool> setDailyReminderEnabled(bool enabled) async {
    if (enabled) {
      final granted = await _notificationService.requestPermission();
      if (!granted) {
        _dailyReminderEnabled = false;
        await _prefs?.setBool(_kDailyReminderEnabled, false);
        notifyListeners();
        return false;
      }
      await _notificationService.scheduleDailyReminder(
        time: _reminderTime,
        dailyGoal: _dailyGoal,
      );
    } else {
      await _notificationService.cancelDailyReminder();
    }
    _dailyReminderEnabled = enabled;
    await _prefs?.setBool(_kDailyReminderEnabled, enabled);
    notifyListeners();
    return true;
  }

  Future<void> setReminderTime(TimeOfDay time) async {
    _reminderTime = time;
    await _prefs?.setInt(_kReminderHour, time.hour);
    await _prefs?.setInt(_kReminderMinute, time.minute);
    if (_dailyReminderEnabled) {
      await _notificationService.scheduleDailyReminder(
        time: _reminderTime,
        dailyGoal: _dailyGoal,
      );
    }
    notifyListeners();
  }

  Future<bool> setGoalNotificationEnabled(bool enabled) async {
    if (enabled) {
      final granted = await _notificationService.requestPermission();
      if (!granted) {
        _goalNotificationEnabled = false;
        await _prefs?.setBool(_kGoalNotificationEnabled, false);
        notifyListeners();
        return false;
      }
    }
    _goalNotificationEnabled = enabled;
    await _prefs?.setBool(_kGoalNotificationEnabled, enabled);
    notifyListeners();
    return true;
  }

  Future<void> setBackgroundTrackingEnabled(bool enabled) async {
    _backgroundTrackingEnabled = enabled;
    await _prefs?.setBool(_kBackgroundTrackingEnabled, enabled);
    if (enabled) {
      await _notificationService.requestPermission();
      await _stepService.startBackgroundService(_dailyGoal);
    } else {
      await _stepService.stopBackgroundService();
    }
    notifyListeners();
  }

  Future<void> markGoalNotifiedToday(String dateKey) async {
    _lastGoalNotifiedDate = dateKey;
    await _prefs?.setString(_kLastGoalNotifiedDate, dateKey);
  }

  Map<String, dynamic> toBackupMap() => {
        'daily_goal': _dailyGoal,
        'stride_length_cm': _strideLengthCm,
        'distance_unit': _distanceUnit.name,
        'theme_mode': _themeMode.name,
        'daily_reminder_enabled': _dailyReminderEnabled,
        'reminder_hour': _reminderTime.hour,
        'reminder_minute': _reminderTime.minute,
        'goal_notification_enabled': _goalNotificationEnabled,
      };

  Future<void> restoreFromBackupMap(Map<String, dynamic> map) async {
    if (map['daily_goal'] is num) {
      await setDailyGoal((map['daily_goal'] as num).toInt());
    }
    if (map['stride_length_cm'] is num) {
      await setStrideLengthCm((map['stride_length_cm'] as num).toDouble());
    }
    if (map['distance_unit'] is String) {
      await setDistanceUnit(
        map['distance_unit'] == 'kilometers'
            ? DistanceUnit.kilometers
            : DistanceUnit.miles,
      );
    }
    if (map['theme_mode'] is String) {
      await setThemeMode(switch (map['theme_mode']) {
        'dark' => ThemeMode.dark,
        'system' => ThemeMode.system,
        _ => ThemeMode.light,
      });
    }
    if (map['reminder_hour'] is num && map['reminder_minute'] is num) {
      await setReminderTime(TimeOfDay(
        hour: (map['reminder_hour'] as num).toInt(),
        minute: (map['reminder_minute'] as num).toInt(),
      ));
    }
    if (map['daily_reminder_enabled'] is bool) {
      await setDailyReminderEnabled(map['daily_reminder_enabled'] as bool);
    }
    if (map['goal_notification_enabled'] is bool) {
      await setGoalNotificationEnabled(map['goal_notification_enabled'] as bool);
    }
  }

  Future<void> resetToDefaults() async {
    await _notificationService.cancelDailyReminder();
    await _stepService.stopBackgroundService();
    _dailyGoal = 10000;
    _strideLengthCm = 76.0;
    _distanceUnit = DistanceUnit.miles;
    _themeMode = ThemeMode.light;
    _dailyReminderEnabled = false;
    _reminderTime = const TimeOfDay(hour: 20, minute: 0);
    _goalNotificationEnabled = true;
    _backgroundTrackingEnabled = false;
    _lastGoalNotifiedDate = null;
    _hasCompletedOnboarding = false;
    await _prefs?.clear();
    await _stepService.updateDailyGoal(_dailyGoal);
    notifyListeners();
  }
}
