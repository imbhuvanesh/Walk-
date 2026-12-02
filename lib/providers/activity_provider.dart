import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/daily_activity.dart';
import '../services/export_service.dart';
import '../services/notification_service.dart';
import '../services/step_service.dart';
import '../services/storage_service.dart';
import 'settings_provider.dart';

class ActivityProvider extends ChangeNotifier {
  final StorageService _storage;
  final StepService _stepService;
  final NotificationService _notificationService;
  SettingsProvider _settings;

  final Map<String, DailyActivity> _activitiesByDate = {};

  StreamSubscription<NativeStepSnapshot>? _stepSub;

  bool _hasStepCounter = false;
  bool _hasStepDetector = false;
  bool _hasBarometer = false;
  bool _hasActivityPermission = false;
  bool _isBackgroundRunning = false;
  bool _initialized = false;

  ActivityProvider(
    this._storage,
    this._stepService,
    this._notificationService,
    this._settings,
  );

  void updateSettings(SettingsProvider settings) {
    final oldGoal = _settings.dailyGoal;
    _settings = settings;
    if (oldGoal != settings.dailyGoal) {
      final today = todayKey;
      final existing = _activitiesByDate[today];
      if (existing != null) {
        final updated = existing.copyWith(goal: settings.dailyGoal);
        _activitiesByDate[today] = updated;
        _storage.upsertDailyActivity(updated);
      }
      notifyListeners();
    }
  }

  bool get initialized => _initialized;
  bool get hasStepCounter => _hasStepCounter;
  bool get hasStepDetector => _hasStepDetector;
  bool get hasAnyStepSensor => _hasStepCounter || _hasStepDetector;
  bool get hasBarometer => _hasBarometer;
  bool get hasActivityPermission => _hasActivityPermission;
  bool get isBackgroundRunning => _isBackgroundRunning;

  String get todayKey => DailyActivity.formatDateKey(DateTime.now());

  DailyActivity get todayActivity {
    final key = todayKey;
    return _activitiesByDate[key] ??
        DailyActivity(
          dateKey: key,
          steps: 0,
          floors: 0,
          goal: _settings.dailyGoal,
          updatedAt: DateTime.now(),
        );
  }

  int get todaySteps => todayActivity.steps;
  int get todayFloors => todayActivity.floors;

  Future<void> initialize() async {
    await _loadAllFromDatabase();
    await _syncNativeCapabilitiesAndRecords();
    _listenToSteps();
    if (_settings.backgroundTrackingEnabled && _hasActivityPermission) {
      await _stepService.startBackgroundService(_settings.dailyGoal);
    }
    _initialized = true;
    notifyListeners();
  }

  Future<void> _loadAllFromDatabase() async {
    final list = await _storage.getAllDailyActivities();
    _activitiesByDate.clear();
    for (final a in list) {
      _activitiesByDate[a.dateKey] = a;
    }
  }

  Future<void> _syncNativeCapabilitiesAndRecords() async {
    try {
      final caps = await _stepService.getCapabilities();
      _hasStepCounter = caps.hasStepCounter;
      _hasStepDetector = caps.hasStepDetector;
      _hasBarometer = caps.hasBarometer;
      _hasActivityPermission = caps.hasActivityPermission;
      _isBackgroundRunning = caps.isBackgroundRunning;

      final nativeRecords = await _stepService.getAllNativeDailyRecords();
      for (final entry in nativeRecords.entries) {
        final dateKey = entry.key;
        final existing = _activitiesByDate[dateKey];
        final nativeSteps = entry.value.steps;
        final nativeFloors = entry.value.floors;

        final mergedSteps = math.max(existing?.steps ?? 0, nativeSteps);
        final mergedFloors = math.max(existing?.floors ?? 0, nativeFloors);

        final updated = DailyActivity(
          dateKey: dateKey,
          steps: mergedSteps,
          floors: mergedFloors,
          goal: existing?.goal ?? _settings.dailyGoal,
          updatedAt: DateTime.now(),
        );
        _activitiesByDate[dateKey] = updated;
        await _storage.upsertDailyActivity(updated);
      }

      final key = todayKey;
      if (!_activitiesByDate.containsKey(key)) {
        final today = DailyActivity(
          dateKey: key,
          steps: 0,
          floors: 0,
          goal: _settings.dailyGoal,
          updatedAt: DateTime.now(),
        );
        _activitiesByDate[key] = today;
        await _storage.upsertDailyActivity(today);
      }
    } catch (e) {
      debugPrint('Native step sync error: $e');
    }
  }

  void _listenToSteps() {
    _stepSub?.cancel();
    _stepSub = _stepService.stepStream.listen(
      (snapshot) async {
        _hasStepCounter = snapshot.hasStepCounter;
        _hasStepDetector = snapshot.hasStepDetector;
        _hasBarometer = snapshot.hasBarometer;
        _hasActivityPermission = snapshot.hasActivityPermission;
        _isBackgroundRunning = snapshot.isBackgroundRunning;

        if (snapshot.dateKey.isNotEmpty) {
          final existing = _activitiesByDate[snapshot.dateKey];
          final mergedSteps = math.max(existing?.steps ?? 0, snapshot.steps);
          final mergedFloors = math.max(existing?.floors ?? 0, snapshot.floors);
          final updated = DailyActivity(
            dateKey: snapshot.dateKey,
            steps: mergedSteps,
            floors: mergedFloors,
            goal: _settings.dailyGoal,
            updatedAt: DateTime.now(),
          );
          _activitiesByDate[snapshot.dateKey] = updated;
          await _storage.upsertDailyActivity(updated);
          await _checkGoalCompletionNotification(updated);
          notifyListeners();
        }
      },
      onError: (Object err) {
        debugPrint('Step stream error: $err');
      },
    );
  }

  Future<bool> requestStepPermission() async {
    final status = await _stepService.requestActivityPermission();
    final granted = status.isGranted;
    await refreshSensors();
    return granted;
  }

  Future<void> refreshSensors() async {
    await _syncNativeCapabilitiesAndRecords();
    if (_hasActivityPermission) {
      await _stepService.startForegroundListening();
    }
    notifyListeners();
  }

  Future<void> _checkGoalCompletionNotification(DailyActivity today) async {
    if (today.dateKey != todayKey) return;
    if (!_settings.goalNotificationEnabled) return;
    if (today.steps < _settings.dailyGoal) return;
    if (_settings.lastGoalNotifiedDate == today.dateKey) return;

    await _settings.markGoalNotifiedToday(today.dateKey);
    await _notificationService.showGoalAchievedNotification(
      today.steps,
      _settings.dailyGoal,
    );
  }

  List<DailyActivity> getActivitiesForLastDays(int daysCount) {
    final now = DateTime.now();
    final todayDate = DateTime(now.year, now.month, now.day);
    final result = <DailyActivity>[];
    for (int i = daysCount - 1; i >= 0; i--) {
      final day = todayDate.subtract(Duration(days: i));
      final key = DailyActivity.formatDateKey(day);
      result.add(
        _activitiesByDate[key] ??
            DailyActivity(
              dateKey: key,
              steps: 0,
              floors: 0,
              goal: _settings.dailyGoal,
              updatedAt: day,
            ),
      );
    }
    return result;
  }

  List<DailyActivity> get allRecordedActivities {
    final list = _activitiesByDate.values.toList()
      ..sort((a, b) => a.dateKey.compareTo(b.dateKey));
    return list;
  }

  DailyActivity? get yesterdayActivity {
    final yesterday = DateTime.now().subtract(const Duration(days: 1));
    final key = DailyActivity.formatDateKey(yesterday);
    return _activitiesByDate[key];
  }

  int get currentStreak {
    final now = DateTime.now();
    var cursor = DateTime(now.year, now.month, now.day);
    final todayAct = _activitiesByDate[DailyActivity.formatDateKey(cursor)];
    int streak = 0;

    if (todayAct != null && todayAct.goalAchieved) {
      streak = 1;
      cursor = cursor.subtract(const Duration(days: 1));
    } else {
      cursor = cursor.subtract(const Duration(days: 1));
    }

    while (true) {
      final key = DailyActivity.formatDateKey(cursor);
      final act = _activitiesByDate[key];
      if (act != null && act.goalAchieved) {
        streak++;
        cursor = cursor.subtract(const Duration(days: 1));
      } else {
        break;
      }
    }
    return streak;
  }

  int get longestStreak {
    final sorted = allRecordedActivities;
    if (sorted.isEmpty) return 0;
    int best = 0;
    int current = 0;
    DateTime? prevDate;
    for (final a in sorted) {
      if (!a.goalAchieved) {
        current = 0;
        prevDate = a.date;
        continue;
      }
      if (prevDate != null && a.date.difference(prevDate).inDays == 1) {
        current++;
      } else {
        current = 1;
      }
      if (current > best) best = current;
      prevDate = a.date;
    }
    return best;
  }

  int get bestSingleDaySteps {
    int best = 0;
    for (final a in _activitiesByDate.values) {
      if (a.steps > best) best = a.steps;
    }
    return best;
  }

  DailyActivity? get bestDayActivity {
    if (_activitiesByDate.isEmpty) return null;
    DailyActivity? best;
    for (final a in _activitiesByDate.values) {
      if (best == null || a.steps > best.steps) {
        best = a;
      }
    }
    return best;
  }

  int get lifetimeSteps =>
      _activitiesByDate.values.fold(0, (sum, a) => sum + a.steps);

  Future<void> reloadAfterRestore() async {
    await _loadAllFromDatabase();
    await _syncNativeCapabilitiesAndRecords();
    notifyListeners();
  }

  Future<ImportResult> importHistoricalActivities(
    List<DailyActivity> incoming,
  ) async {
    int importedCount = 0;
    int mergedCount = 0;
    int skippedCount = 0;

    for (final item in incoming) {
      final existing = _activitiesByDate[item.dateKey];
      if (existing == null) {
        final toSave = item.copyWith(
          goal: item.goal > 0 ? item.goal : _settings.dailyGoal,
          updatedAt: DateTime.now(),
        );
        _activitiesByDate[item.dateKey] = toSave;
        await _storage.upsertDailyActivity(toSave);
        importedCount++;
      } else {
        final mergedSteps = math.max(existing.steps, item.steps);
        final mergedFloors = math.max(existing.floors, item.floors);
        if (mergedSteps == existing.steps && mergedFloors == existing.floors) {
          skippedCount++;
          continue;
        }
        final updated = existing.copyWith(
          steps: mergedSteps,
          floors: mergedFloors,
          updatedAt: DateTime.now(),
        );
        _activitiesByDate[item.dateKey] = updated;
        await _storage.upsertDailyActivity(updated);
        mergedCount++;
      }
    }

    notifyListeners();
    return ImportResult(
      importedCount: importedCount,
      mergedCount: mergedCount,
      skippedCount: skippedCount,
    );
  }

  Future<void> resetAllData() async {
    await _storage.clearAllData();
    await _stepService.clearNativeDailyData();
    await _settings.resetToDefaults();
    _activitiesByDate.clear();
    final key = todayKey;
    final emptyToday = DailyActivity(
      dateKey: key,
      steps: 0,
      floors: 0,
      goal: _settings.dailyGoal,
      updatedAt: DateTime.now(),
    );
    _activitiesByDate[key] = emptyToday;
    await _storage.upsertDailyActivity(emptyToday);
    notifyListeners();
  }

  @override
  void dispose() {
    _stepSub?.cancel();
    super.dispose();
  }
}
