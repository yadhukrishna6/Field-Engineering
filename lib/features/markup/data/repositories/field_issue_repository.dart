import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/database_tables.dart';
import '../../domain/models/field_issue.dart';

abstract class FieldIssueRepository {
  Future<List<FieldIssue>> getAllIssues({String? drawingId});
  Future<void> saveIssue(FieldIssue issue);
  Future<void> deleteIssue(String id);
}

class SqliteFieldIssueRepository implements FieldIssueRepository {
  final List<FieldIssue> _memoryFallback = [];

  @override
  Future<List<FieldIssue>> getAllIssues({String? drawingId}) async {
    try {
      final db = await AppDatabase.instance.database;
      final rows = await db.query(
        DatabaseTables.fieldIssues,
        where: drawingId != null ? '${DatabaseTables.colDrawingId} = ?' : null,
        whereArgs: drawingId != null ? [drawingId] : null,
        orderBy: '${DatabaseTables.colUpdatedAt} DESC',
      );
      final parsed = rows
          .map((row) => FieldIssue.fromJson(
              jsonDecode(row[DatabaseTables.colPayload] as String) as Map<String, dynamic>))
          .toList();
      if (drawingId == null) {
        _memoryFallback
          ..clear()
          ..addAll(parsed);
      }
      return parsed;
    } catch (_) {
      return drawingId == null
          ? List<FieldIssue>.from(_memoryFallback)
          : _memoryFallback.where((i) => i.drawingId == drawingId).toList();
    }
  }

  @override
  Future<void> saveIssue(FieldIssue issue) async {
    final idx = _memoryFallback.indexWhere((i) => i.id == issue.id);
    if (idx >= 0) {
      _memoryFallback[idx] = issue;
    } else {
      _memoryFallback.insert(0, issue);
    }
    try {
      final db = await AppDatabase.instance.database;
      await db.insert(
        DatabaseTables.fieldIssues,
        {
          DatabaseTables.colId: issue.id,
          DatabaseTables.colIssueNumber: issue.issueNumber,
          DatabaseTables.colDrawingId: issue.drawingId,
          DatabaseTables.colStatus: issue.status.name,
          DatabaseTables.colPriority: issue.priority.name,
          DatabaseTables.colPayload: jsonEncode(issue.toJson()),
          DatabaseTables.colUpdatedAt: issue.updatedAt.toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {}
  }

  @override
  Future<void> deleteIssue(String id) async {
    _memoryFallback.removeWhere((i) => i.id == id);
    try {
      final db = await AppDatabase.instance.database;
      await db.delete(
        DatabaseTables.fieldIssues,
        where: '${DatabaseTables.colId} = ?',
        whereArgs: [id],
      );
    } catch (_) {}
  }
}

final fieldIssueRepositoryProvider = Provider<FieldIssueRepository>((ref) {
  return SqliteFieldIssueRepository();
});
