import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/database_tables.dart';
import '../domain/models/field_session.dart';

abstract class FieldSessionRepository {
  Future<List<FieldSession>> getSessions();
  Future<void> saveSession(FieldSession session);
  Future<List<AuditLogEntry>> getAuditLogs(String drawingId);
  Future<void> appendAuditLog(AuditLogEntry entry);
}

class SqliteFieldSessionRepository implements FieldSessionRepository {
  final List<FieldSession> _sessions = [];
  final List<AuditLogEntry> _audits = [];

  @override
  Future<List<FieldSession>> getSessions() async {
    try {
      final db = await AppDatabase.instance.database;
      final rows = await db.query(
        DatabaseTables.fieldSessions,
        orderBy: '${DatabaseTables.colUpdatedAt} DESC',
      );
      final parsed = rows
          .map((r) => FieldSession.fromJson(
              jsonDecode(r[DatabaseTables.colPayload] as String) as Map<String, dynamic>))
          .toList();
      _sessions
        ..clear()
        ..addAll(parsed);
      return parsed;
    } catch (_) {
      return List<FieldSession>.from(_sessions);
    }
  }

  @override
  Future<void> saveSession(FieldSession session) async {
    final idx = _sessions.indexWhere((s) => s.id == session.id);
    if (idx >= 0) {
      _sessions[idx] = session;
    } else {
      _sessions.insert(0, session);
    }
    try {
      final db = await AppDatabase.instance.database;
      await db.insert(
        DatabaseTables.fieldSessions,
        {
          DatabaseTables.colId: session.id,
          DatabaseTables.colPayload: jsonEncode(session.toJson()),
          DatabaseTables.colUpdatedAt: (session.endedAt ?? session.startedAt).toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {}
  }

  @override
  Future<List<AuditLogEntry>> getAuditLogs(String drawingId) async {
    try {
      final db = await AppDatabase.instance.database;
      final rows = await db.query(
        DatabaseTables.auditLogs,
        where: '${DatabaseTables.colDrawingId} = ?',
        whereArgs: [drawingId],
        orderBy: '${DatabaseTables.colCreatedAt} DESC',
      );
      return rows
          .map((r) => AuditLogEntry.fromJson(
              jsonDecode(r[DatabaseTables.colPayload] as String) as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return _audits.where((a) => a.drawingId == drawingId).toList();
    }
  }

  @override
  Future<void> appendAuditLog(AuditLogEntry entry) async {
    _audits.insert(0, entry);
    try {
      final db = await AppDatabase.instance.database;
      await db.insert(
        DatabaseTables.auditLogs,
        {
          DatabaseTables.colId: entry.id,
          DatabaseTables.colDrawingId: entry.drawingId,
          DatabaseTables.colPayload: jsonEncode(entry.toJson()),
          DatabaseTables.colCreatedAt: entry.timestamp.toIso8601String(),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {}
  }
}

class FieldSessionsState {
  final List<FieldSession> sessions;
  final bool isLoading;

  const FieldSessionsState({
    this.sessions = const [],
    this.isLoading = false,
  });

  FieldSession? get activeSession =>
      sessions.where((s) => s.isActive).firstOrNull;
}

class FieldSessionsController extends StateNotifier<FieldSessionsState> {
  final FieldSessionRepository _repository;

  FieldSessionsController(this._repository) : super(const FieldSessionsState()) {
    loadSessions();
  }

  Future<void> loadSessions() async {
    state = FieldSessionsState(sessions: state.sessions, isLoading: true);
    final items = await _repository.getSessions();
    if (!mounted) return;
    state = FieldSessionsState(sessions: items, isLoading: false);
  }

  Future<FieldSession> startSession({
    required String engineerName,
    String? projectId,
    String projectName = 'General Site Visit',
    String notes = '',
  }) async {
    final existing = state.activeSession;
    if (existing != null) {
      await endSession(existing.id);
    }
    final now = DateTime.now();
    final session = FieldSession(
      id: 'ses-${now.millisecondsSinceEpoch}',
      projectId: projectId,
      projectName: projectName.trim().isEmpty ? 'General Site Visit' : projectName.trim(),
      engineerName: engineerName.trim().isEmpty ? 'Field Engineer' : engineerName.trim(),
      startedAt: now,
      notes: notes.trim(),
      isActive: true,
    );
    await _repository.saveSession(session);
    if (!mounted) return session;
    state = FieldSessionsState(sessions: [session, ...state.sessions]);
    return session;
  }

  Future<void> endSession(String sessionId, {String? notes}) async {
    final idx = state.sessions.indexWhere((s) => s.id == sessionId);
    if (idx == -1) return;
    final updated = state.sessions[idx].copyWith(
      endedAt: DateTime.now(),
      isActive: false,
      notes: notes ?? state.sessions[idx].notes,
    );
    await _repository.saveSession(updated);
    if (!mounted) return;
    final copy = List<FieldSession>.from(state.sessions);
    copy[idx] = updated;
    state = FieldSessionsState(sessions: copy);
  }

  Future<void> recordDrawingVisited(String drawingId) async {
    final active = state.activeSession;
    if (active == null || active.drawingIds.contains(drawingId)) return;
    final updated = active.copyWith(drawingIds: [...active.drawingIds, drawingId]);
    await _repository.saveSession(updated);
    if (!mounted) return;
    final idx = state.sessions.indexWhere((s) => s.id == active.id);
    if (idx != -1) {
      final copy = List<FieldSession>.from(state.sessions);
      copy[idx] = updated;
      state = FieldSessionsState(sessions: copy);
    }
  }
}

final fieldSessionRepositoryProvider = Provider<FieldSessionRepository>((ref) {
  return SqliteFieldSessionRepository();
});

final fieldSessionsControllerProvider =
    StateNotifierProvider<FieldSessionsController, FieldSessionsState>((ref) {
  final repo = ref.watch(fieldSessionRepositoryProvider);
  return FieldSessionsController(repo);
});
