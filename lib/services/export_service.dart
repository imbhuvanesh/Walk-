import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/daily_activity.dart';
import 'storage_service.dart';

class ImportResult {
  final int importedCount;
  final int mergedCount;
  final int skippedCount;

  const ImportResult({
    required this.importedCount,
    required this.mergedCount,
    required this.skippedCount,
  });

  int get totalProcessed => importedCount + mergedCount;
}

class ExportService {
  final StorageService _storage;

  ExportService(this._storage);

  Future<void> shareTextSummary(String summaryText) async {
    await SharePlus.instance.share(
      ShareParams(
        text: summaryText,
        subject: 'Walk++ Activity Summary',
      ),
    );
  }

  /// Captures the widget tree under [boundaryKey] at high resolution, writes a
  /// temporary PNG file, and opens the native Android share sheet with the image.
  Future<String> shareCapturedScreenshot(
    GlobalKey boundaryKey, {
    String filePrefix = 'walk_pp_steps',
    double pixelRatio = 3.0,
  }) async {
    final renderObject = boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) {
      throw StateError('Screenshot target is not ready yet.');
    }

    final ui.Image image = await renderObject.toImage(pixelRatio: pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (byteData == null) {
      throw StateError('Failed to encode screenshot as PNG.');
    }

    final pngBytes = byteData.buffer.asUint8List();
    final tempDir = await getTemporaryDirectory();
    final stamp =
        DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
    final file = File(p.join(tempDir.path, '${filePrefix}_$stamp.png'));
    await file.writeAsBytes(pngBytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
      ),
    );
    return file.path;
  }

  Future<String> exportCsv({
    required double strideLengthCm,
    required DistanceUnit unit,
  }) async {
    final activities = await _storage.getAllDailyActivities();

    final buffer = StringBuffer();
    buffer.writeln('Date,Steps,Floors,Goal,Distance(${unit.shortLabel})');

    for (final a in activities) {
      final dist = a.distanceInUnit(strideLengthCm, unit).toStringAsFixed(2);
      buffer.writeln('${a.dateKey},${a.steps},${a.floors},${a.goal},$dist');
    }

    final dir = await getApplicationDocumentsDirectory();
    final stamp =
        DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
    final file = File(p.join(dir.path, 'walk_pp_export_$stamp.csv'));
    await file.writeAsString(buffer.toString());

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: 'Walk++ Activity CSV Export',
      ),
    );
    return file.path;
  }

  Future<String> createJsonBackup(Map<String, dynamic> settingsMap) async {
    final dbData = await _storage.exportAllTables();
    final payload = {
      'app': 'Walk++',
      'schema_version': 1,
      'exported_at': DateTime.now().toIso8601String(),
      'settings': settingsMap,
      'data': dbData,
    };

    final dir = await getApplicationDocumentsDirectory();
    final stamp =
        DateTime.now().toIso8601String().replaceAll(':', '-').split('.').first;
    final file = File(p.join(dir.path, 'walk_pp_backup_$stamp.json'));
    await file.writeAsString(const JsonEncoder.withIndent('  ').convert(payload));

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: 'Walk++ Backup File',
      ),
    );
    return file.path;
  }

  /// Picks a JSON backup file, validates its structure, restores SQLite tables,
  /// and returns the restored settings map (or null if cancelled).
  Future<Map<String, dynamic>?> restoreFromJsonBackup() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (files.isEmpty) return null;
    final path = files.first.path;
    if (path == null) {
      throw const FormatException('Unable to read the selected file path.');
    }

    final rawText = await File(path).readAsString();
    final decoded = jsonDecode(rawText);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid backup format.');
    }
    if (decoded['app'] != 'Walk++' || decoded['data'] is! Map) {
      throw const FormatException('This file is not a valid Walk++ backup.');
    }

    final data = Map<String, dynamic>.from(decoded['data'] as Map);
    await _storage.restoreAllTables(data);

    final settingsRaw = decoded['settings'];
    if (settingsRaw is Map) {
      return Map<String, dynamic>.from(settingsRaw);
    }
    return <String, dynamic>{};
  }

  /// Picks a CSV or JSON file containing previous walk/step history and parses
  /// normalized DailyActivity records (deduplicated by dateKey).
  Future<List<DailyActivity>?> pickAndParseWalkHistory({
    required int defaultGoal,
  }) async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv', 'json', 'txt'],
    );
    if (files.isEmpty) return null;
    final path = files.first.path;
    if (path == null) {
      throw const FormatException('Unable to read the selected file path.');
    }
    final content = await File(path).readAsString();
    return parseWalkHistoryText(content, defaultGoal: defaultGoal);
  }

  /// Parses JSON (Walk++ backup or array of records) or CSV (`date,steps[,floors,goal]`)
  /// into deduplicated [DailyActivity] records.
  static List<DailyActivity> parseWalkHistoryText(
    String rawText, {
    required int defaultGoal,
  }) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('The selected file is empty.');
    }

    final byDate = <String, DailyActivity>{};

    if (trimmed.startsWith('{') || trimmed.startsWith('[')) {
      final decoded = jsonDecode(trimmed);
      final List<dynamic> list;
      if (decoded is List) {
        list = decoded;
      } else if (decoded is Map<String, dynamic>) {
        if (decoded['data'] is Map &&
            (decoded['data'] as Map)['daily_activities'] is List) {
          list = (decoded['data'] as Map)['daily_activities'] as List<dynamic>;
        } else if (decoded['daily_activities'] is List) {
          list = decoded['daily_activities'] as List<dynamic>;
        } else {
          throw const FormatException('Unrecognized JSON history structure.');
        }
      } else {
        throw const FormatException('Unrecognized JSON format.');
      }

      for (final entry in list) {
        if (entry is! Map) continue;
        final m = Map<String, dynamic>.from(entry);
        final rawDate = (m['date_key'] ?? m['date'] ?? m['day'])?.toString();
        final dateKey = _normalizeDateKey(rawDate);
        final steps = _toNonNegativeInt(m['steps']);
        if (dateKey == null || steps == null) continue;
        final floors = _toNonNegativeInt(m['floors']) ?? 0;
        final goal = _toNonNegativeInt(m['goal']) ?? defaultGoal;
        _mergeIntoMap(
          byDate,
          DailyActivity(
            dateKey: dateKey,
            steps: steps,
            floors: floors,
            goal: goal > 0 ? goal : defaultGoal,
            updatedAt: DateTime.now(),
          ),
        );
      }
      return byDate.values.toList();
    }

    // Parse CSV / delimited text
    final lines = const LineSplitter()
        .convert(trimmed)
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    if (lines.isEmpty) {
      throw const FormatException('No rows found in CSV file.');
    }

    int dateCol = 0;
    int stepsCol = 1;
    int floorsCol = 2;
    int goalCol = 3;
    int startRow = 0;

    final firstCols = lines.first.split(',').map((c) => c.trim().toLowerCase()).toList();
    final hasHeader = firstCols.any((c) =>
        c.contains('date') || c.contains('step') || c.contains('day'));
    if (hasHeader) {
      startRow = 1;
      dateCol = firstCols.indexWhere((c) => c.contains('date') || c.contains('day'));
      stepsCol = firstCols.indexWhere((c) => c.contains('step'));
      floorsCol = firstCols.indexWhere((c) => c.contains('floor'));
      goalCol = firstCols.indexWhere((c) => c.contains('goal'));
      if (dateCol < 0 || stepsCol < 0) {
        throw const FormatException('CSV header must include Date and Steps columns.');
      }
    }

    for (int i = startRow; i < lines.length; i++) {
      final cols = lines[i].split(',').map((c) => c.trim()).toList();
      if (dateCol >= cols.length || stepsCol >= cols.length) continue;
      final dateKey = _normalizeDateKey(cols[dateCol]);
      final steps = _toNonNegativeInt(cols[stepsCol]);
      if (dateKey == null || steps == null) continue;

      final floors = (floorsCol >= 0 && floorsCol < cols.length)
          ? (_toNonNegativeInt(cols[floorsCol]) ?? 0)
          : 0;
      final goal = (goalCol >= 0 && goalCol < cols.length)
          ? (_toNonNegativeInt(cols[goalCol]) ?? defaultGoal)
          : defaultGoal;

      _mergeIntoMap(
        byDate,
        DailyActivity(
          dateKey: dateKey,
          steps: steps,
          floors: floors,
          goal: goal > 0 ? goal : defaultGoal,
          updatedAt: DateTime.now(),
        ),
      );
    }

    if (byDate.isEmpty) {
      throw const FormatException(
          'No valid date/step rows found. Expected YYYY-MM-DD,steps.');
    }
    return byDate.values.toList();
  }

  static void _mergeIntoMap(
    Map<String, DailyActivity> map,
    DailyActivity incoming,
  ) {
    final existing = map[incoming.dateKey];
    if (existing == null) {
      map[incoming.dateKey] = incoming;
    } else {
      map[incoming.dateKey] = existing.copyWith(
        steps: incoming.steps > existing.steps ? incoming.steps : existing.steps,
        floors:
            incoming.floors > existing.floors ? incoming.floors : existing.floors,
        updatedAt: DateTime.now(),
      );
    }
  }

  static int? _toNonNegativeInt(Object? raw) {
    if (raw == null) return null;
    if (raw is int) return raw >= 0 ? raw : null;
    if (raw is num) return raw >= 0 ? raw.toInt() : null;
    final cleaned = raw.toString().replaceAll(',', '').trim();
    final val = int.tryParse(cleaned);
    if (val == null || val < 0) return null;
    return val;
  }

  static String? _normalizeDateKey(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final s = raw.trim();
    final iso = DateTime.tryParse(s);
    if (iso != null) {
      return DailyActivity.formatDateKey(iso);
    }
    for (final fmt in ['MM/dd/yyyy', 'M/d/yyyy', 'dd/MM/yyyy', 'yyyy/MM/dd']) {
      try {
        final dt = DateFormat(fmt).parseStrict(s);
        return DailyActivity.formatDateKey(dt);
      } catch (_) {}
    }
    return null;
  }
}
