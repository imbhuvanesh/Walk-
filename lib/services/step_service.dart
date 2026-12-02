import 'dart:async';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

class SensorCapabilities {
  final bool hasStepCounter;
  final bool hasStepDetector;
  final bool hasBarometer;
  final bool hasActivityPermission;
  final bool isBackgroundRunning;
  final bool isBackgroundEnabled;

  const SensorCapabilities({
    required this.hasStepCounter,
    required this.hasStepDetector,
    required this.hasBarometer,
    required this.hasActivityPermission,
    required this.isBackgroundRunning,
    required this.isBackgroundEnabled,
  });

  bool get hasAnyStepSensor => hasStepCounter || hasStepDetector;

  factory SensorCapabilities.fromMap(Map<dynamic, dynamic> map) =>
      SensorCapabilities(
        hasStepCounter: map['hasStepCounter'] as bool? ?? false,
        hasStepDetector: map['hasStepDetector'] as bool? ?? false,
        hasBarometer: map['hasBarometer'] as bool? ?? false,
        hasActivityPermission: map['hasActivityPermission'] as bool? ?? false,
        isBackgroundRunning: map['isBackgroundRunning'] as bool? ?? false,
        isBackgroundEnabled: map['isBackgroundEnabled'] as bool? ?? false,
      );
}

class NativeStepSnapshot {
  final String dateKey;
  final int steps;
  final int floors;
  final bool hasStepCounter;
  final bool hasStepDetector;
  final bool hasBarometer;
  final bool hasActivityPermission;
  final bool isBackgroundRunning;

  const NativeStepSnapshot({
    required this.dateKey,
    required this.steps,
    required this.floors,
    required this.hasStepCounter,
    required this.hasStepDetector,
    required this.hasBarometer,
    required this.hasActivityPermission,
    required this.isBackgroundRunning,
  });

  bool get hasAnyStepSensor => hasStepCounter || hasStepDetector;

  factory NativeStepSnapshot.fromMap(Map<dynamic, dynamic> map) =>
      NativeStepSnapshot(
        dateKey: map['dateKey'] as String? ?? '',
        steps: (map['steps'] as num?)?.toInt() ?? 0,
        floors: (map['floors'] as num?)?.toInt() ?? 0,
        hasStepCounter: map['hasStepCounter'] as bool? ?? false,
        hasStepDetector: map['hasStepDetector'] as bool? ?? false,
        hasBarometer: map['hasBarometer'] as bool? ?? false,
        hasActivityPermission: map['hasActivityPermission'] as bool? ?? false,
        isBackgroundRunning: map['isBackgroundRunning'] as bool? ?? false,
      );
}

class StepService {
  static const _methodChannel = MethodChannel('com.walkpp.walk_pp/steps');
  static const _eventChannel = EventChannel('com.walkpp.walk_pp/step_events');

  Stream<NativeStepSnapshot>? _stream;

  Stream<NativeStepSnapshot> get stepStream {
    _stream ??= _eventChannel.receiveBroadcastStream().map((event) {
      return NativeStepSnapshot.fromMap(event as Map<dynamic, dynamic>);
    });
    return _stream!;
  }

  Future<SensorCapabilities> getCapabilities() async {
    final map = await _methodChannel.invokeMethod<Map<dynamic, dynamic>>(
        'getCapabilities');
    return SensorCapabilities.fromMap(map ?? const {});
  }

  Future<NativeStepSnapshot> getTodaySnapshot() async {
    final map = await _methodChannel.invokeMethod<Map<dynamic, dynamic>>(
        'getTodaySnapshot');
    return NativeStepSnapshot.fromMap(map ?? const {});
  }

  Future<Map<String, ({int steps, int floors})>> getAllNativeDailyRecords() async {
    final raw = await _methodChannel.invokeMethod<Map<dynamic, dynamic>>(
        'getAllNativeDailyRecords');
    final result = <String, ({int steps, int floors})>{};
    if (raw == null) return result;
    for (final entry in raw.entries) {
      final dateKey = entry.key as String;
      final values = entry.value as Map<dynamic, dynamic>;
      result[dateKey] = (
        steps: (values['steps'] as num?)?.toInt() ?? 0,
        floors: (values['floors'] as num?)?.toInt() ?? 0,
      );
    }
    return result;
  }

  Future<PermissionStatus> requestActivityPermission() async {
    final status = await Permission.activityRecognition.request();
    if (status.isGranted) {
      await startForegroundListening();
    }
    return status;
  }

  Future<PermissionStatus> checkActivityPermission() async {
    return Permission.activityRecognition.status;
  }

  Future<void> startForegroundListening() async {
    await _methodChannel.invokeMethod('startForegroundListening');
  }

  Future<void> stopForegroundListening() async {
    await _methodChannel.invokeMethod('stopForegroundListening');
  }

  Future<bool> startBackgroundService(int dailyGoal) async {
    final res = await _methodChannel.invokeMethod<bool>(
      'startBackgroundService',
      {'goal': dailyGoal},
    );
    return res ?? false;
  }

  Future<void> stopBackgroundService() async {
    await _methodChannel.invokeMethod('stopBackgroundService');
  }

  Future<void> updateDailyGoal(int dailyGoal) async {
    await _methodChannel.invokeMethod('updateDailyGoal', {'goal': dailyGoal});
  }

  Future<void> clearNativeDailyData() async {
    await _methodChannel.invokeMethod('clearNativeDailyData');
  }

  Future<bool> isIgnoringBatteryOptimizations() async {
    final res = await _methodChannel
        .invokeMethod<bool>('isIgnoringBatteryOptimizations');
    return res ?? false;
  }

  Future<void> requestIgnoreBatteryOptimizations() async {
    await _methodChannel.invokeMethod('requestIgnoreBatteryOptimizations');
  }

  Future<bool> openSupportEmail({
    required String email,
    required String subject,
  }) async {
    final res = await _methodChannel.invokeMethod<bool>(
      'openSupportEmail',
      {'email': email, 'subject': subject},
    );
    return res ?? false;
  }
}
