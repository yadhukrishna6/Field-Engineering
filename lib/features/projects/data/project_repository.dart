import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/database_tables.dart';
import '../domain/models/project.dart';

abstract class ProjectRepository {
  Future<List<Project>> getAllProjects();
  Future<void> saveProject(Project project);
  Future<void> deleteProject(String id);
}

class SqliteProjectRepository implements ProjectRepository {
  final List<Project> _memory = [];

  @override
  Future<List<Project>> getAllProjects() async {
    try {
      final db = await AppDatabase.instance.database;
      final rows = await db.query(
        DatabaseTables.projects,
        orderBy: '${DatabaseTables.colUpdatedAt} DESC',
      );
      final parsed = rows
          .map((r) => Project.fromJson(jsonDecode(r[DatabaseTables.colPayload] as String) as Map<String, dynamic>))
          .toList();
      _memory
        ..clear()
        ..addAll(parsed);
      return parsed;
    } catch (_) {
      return List<Project>.from(_memory);
    }
  }

  @override
  Future<void> saveProject(Project project) async {
    final idx = _memory.indexWhere((p) => p.id == project.id);
    if (idx >= 0) {
      _memory[idx] = project;
    } else {
      _memory.insert(0, project);
    }
    try {
      final db = await AppDatabase.instance.database;
      await db.insert(
        DatabaseTables.projects,
        {
          DatabaseTables.colId: project.id,
          DatabaseTables.colPayload: jsonEncode(project.toJson()),
          DatabaseTables.colUpdatedAt: project.updatedAt.toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {}
  }

  @override
  Future<void> deleteProject(String id) async {
    _memory.removeWhere((p) => p.id == id);
    try {
      final db = await AppDatabase.instance.database;
      await db.delete(
        DatabaseTables.projects,
        where: '${DatabaseTables.colId} = ?',
        whereArgs: [id],
      );
    } catch (_) {}
  }
}

final projectRepositoryProvider = Provider<ProjectRepository>((ref) {
  return SqliteProjectRepository();
});
