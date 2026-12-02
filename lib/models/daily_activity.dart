import 'package:intl/intl.dart';

enum DistanceUnit {
  miles,
  kilometers;

  String get shortLabel => this == DistanceUnit.miles ? 'mi' : 'km';
  String get fullLabel => this == DistanceUnit.miles ? 'Miles' : 'Kilometers';
}

class DailyActivity {
  final String dateKey; // YYYY-MM-DD
  final int steps;
  final int floors;
  final int goal;
  final DateTime updatedAt;

  const DailyActivity({
    required this.dateKey,
    required this.steps,
    required this.floors,
    required this.goal,
    required this.updatedAt,
  });

  DateTime get date => DateTime.parse(dateKey);

  bool get goalAchieved => steps >= goal && goal > 0;

  double get goalProgress => goal > 0 ? (steps / goal).clamp(0.0, 10.0) : 0.0;

  double distanceMeters(double strideLengthCm) =>
      steps * (strideLengthCm / 100.0);

  double distanceInUnit(double strideLengthCm, DistanceUnit unit) {
    final meters = distanceMeters(strideLengthCm);
    return unit == DistanceUnit.miles ? meters / 1609.344 : meters / 1000.0;
  }

  String formattedDistance(double strideLengthCm, DistanceUnit unit,
      {bool spaceBeforeUnit = false}) {
    final val = distanceInUnit(strideLengthCm, unit);
    final sep = spaceBeforeUnit ? ' ' : '';
    return '${val.toStringAsFixed(1)}$sep${unit.shortLabel}';
  }

  DailyActivity copyWith({
    String? dateKey,
    int? steps,
    int? floors,
    int? goal,
    DateTime? updatedAt,
  }) {
    return DailyActivity(
      dateKey: dateKey ?? this.dateKey,
      steps: steps ?? this.steps,
      floors: floors ?? this.floors,
      goal: goal ?? this.goal,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'date_key': dateKey,
        'steps': steps,
        'floors': floors,
        'goal': goal,
        'updated_at': updatedAt.toIso8601String(),
      };

  factory DailyActivity.fromMap(Map<String, dynamic> map) => DailyActivity(
        dateKey: map['date_key'] as String,
        steps: (map['steps'] as num).toInt(),
        floors: (map['floors'] as num?)?.toInt() ?? 0,
        goal: (map['goal'] as num?)?.toInt() ?? 10000,
        updatedAt: DateTime.tryParse(map['updated_at'] as String? ?? '') ??
            DateTime.now(),
      );

  static String formatDateKey(DateTime dt) =>
      DateFormat('yyyy-MM-dd').format(dt);
}
