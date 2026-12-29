import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_tables.dart';
import '../../domain/models/drawing_calibration.dart';

abstract class CalibrationRepository {
  Future<DrawingCalibration?> getCalibration(String drawingId, int pageNumber);
  Future<void> saveCalibration(DrawingCalibration calibration);
  Future<void> deleteCalibration(String drawingId, int pageNumber);
}

class SqliteCalibrationRepository implements CalibrationRepository {
  final Map<String, DrawingCalibration> _memoryFallback = {};

  String _key(String drawingId, int pageNumber) => '$drawingId:$pageNumber';

  @override
  Future<DrawingCalibration?> getCalibration(String drawingId, int pageNumber) async {
    try {
      final db = await AppDatabase.instance.database;
      final rows = await db.query(
        DatabaseTables.drawingCalibrations,
        where: '${DatabaseTables.colDrawingId} = ? AND ${DatabaseTables.colPageNumber} = ?',
        whereArgs: [drawingId, pageNumber],
        limit: 1,
      );
      if (rows.isNotEmpty) {
        final payload = rows.first[DatabaseTables.colPayload] as String;
        final cal = DrawingCalibration.fromJson(jsonDecode(payload) as Map<String, dynamic>);
        _memoryFallback[_key(drawingId, pageNumber)] = cal;
        return cal;
      }
    } catch (_) {
      // Fallback for headless tests / environments without platform SQLite plugin
    }
    return _memoryFallback[_key(drawingId, pageNumber)];
  }

  @override
  Future<void> saveCalibration(DrawingCalibration calibration) async {
    _memoryFallback[_key(calibration.drawingId, calibration.pageNumber)] = calibration;
    try {
      final db = await AppDatabase.instance.database;
      await db.insert(
        DatabaseTables.drawingCalibrations,
        {
          DatabaseTables.colDrawingId: calibration.drawingId,
          DatabaseTables.colPageNumber: calibration.pageNumber,
          DatabaseTables.colPayload: jsonEncode(calibration.toJson()),
          DatabaseTables.colUpdatedAt: DateTime.now().toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {
      // Keep in-memory copy alive when SQLite is unavailable (e.g. unit tests)
    }
  }

  @override
  Future<void> deleteCalibration(String drawingId, int pageNumber) async {
    _memoryFallback.remove(_key(drawingId, pageNumber));
    try {
      final db = await AppDatabase.instance.database;
      await db.delete(
        DatabaseTables.drawingCalibrations,
        where: '${DatabaseTables.colDrawingId} = ? AND ${DatabaseTables.colPageNumber} = ?',
        whereArgs: [drawingId, pageNumber],
      );
    } catch (_) {}
  }
}

final calibrationRepositoryProvider = Provider<CalibrationRepository>((ref) {
  return SqliteCalibrationRepository();
});
