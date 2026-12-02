import 'dart:async';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/daily_activity.dart';

class StorageService {
  static const _dbName = 'walk_pp.db';
  static const _dbVersion = 1;

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbDir = await getDatabasesPath();
    final path = p.join(dbDir, _dbName);
    _db = await openDatabase(
      path,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE daily_activities (
            date_key TEXT PRIMARY KEY,
            steps INTEGER NOT NULL,
            floors INTEGER NOT NULL DEFAULT 0,
            goal INTEGER NOT NULL DEFAULT 10000,
            updated_at TEXT NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  Future<void> upsertDailyActivity(DailyActivity activity) async {
    final db = await database;
    await db.insert(
      'daily_activities',
      activity.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<DailyActivity?> getDailyActivity(String dateKey) async {
    final db = await database;
    final rows = await db.query(
      'daily_activities',
      where: 'date_key = ?',
      whereArgs: [dateKey],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return DailyActivity.fromMap(rows.first);
  }

  Future<List<DailyActivity>> getAllDailyActivities() async {
    final db = await database;
    final rows = await db.query(
      'daily_activities',
      orderBy: 'date_key ASC',
    );
    return rows.map(DailyActivity.fromMap).toList();
  }

  Future<Map<String, dynamic>> exportAllTables() async {
    final activities = await getAllDailyActivities();
    return {
      'daily_activities': activities.map((e) => e.toMap()).toList(),
    };
  }

  Future<void> restoreAllTables(Map<String, dynamic> data) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('daily_activities');

      for (final raw in (data['daily_activities'] as List<dynamic>? ?? [])) {
        final item = DailyActivity.fromMap(Map<String, dynamic>.from(raw as Map));
        await txn.insert('daily_activities', item.toMap(),
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  Future<void> clearAllData() async {
    final db = await database;
    await db.delete('daily_activities');
  }
}
