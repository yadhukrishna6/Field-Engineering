import 'package:flutter_test/flutter_test.dart';
import 'package:field_engineering/core/settings/app_preferences_controller.dart';
import 'package:field_engineering/features/field_sessions/data/field_session_repository.dart';
import 'package:field_engineering/features/field_sessions/domain/models/field_session.dart';
import 'package:field_engineering/features/markup/domain/models/drawing_calibration.dart';
import 'package:field_engineering/features/projects/data/project_repository.dart';
import 'package:field_engineering/features/projects/domain/models/project.dart';
import 'package:field_engineering/features/projects/presentation/controllers/projects_controller.dart';

class _MemProjectRepo implements ProjectRepository {
  final List<Project> _items = [];
  @override
  Future<void> deleteProject(String id) async => _items.removeWhere((p) => p.id == id);
  @override
  Future<List<Project>> getAllProjects() async => List.from(_items);
  @override
  Future<void> saveProject(Project project) async {
    _items.removeWhere((p) => p.id == project.id);
    _items.insert(0, project);
  }
}

class _MemSessionRepo implements FieldSessionRepository {
  final List<FieldSession> _sessions = [];
  final List<AuditLogEntry> _audits = [];
  @override
  Future<void> appendAuditLog(AuditLogEntry entry) async => _audits.insert(0, entry);
  @override
  Future<List<AuditLogEntry>> getAuditLogs(String drawingId) async =>
      _audits.where((a) => a.drawingId == drawingId).toList();
  @override
  Future<List<FieldSession>> getSessions() async => List.from(_sessions);
  @override
  Future<void> saveSession(FieldSession session) async {
    _sessions.removeWhere((s) => s.id == session.id);
    _sessions.insert(0, session);
  }
}

void main() {
  group('Phase 3 - Projects Controller', () {
    test('creates, groups drawings, flags offline ready, searches, and deletes projects', () async {
      final ctrl = ProjectsController(_MemProjectRepo());
      final p1 = await ctrl.createProject(
        jobNumber: 'JOB-2026-101',
        name: 'Ghawar Manifold Expansion',
        area: 'Unit 4',
      );
      final p2 = await ctrl.createProject(
        jobNumber: 'JOB-2026-205',
        name: 'Condensate Tank Tie-In',
        area: 'Tank Farm',
      );

      await ctrl.toggleDrawingInProject(p1.id, 'dwg-1');
      await ctrl.toggleDrawingInProject(p1.id, 'dwg-2');
      await ctrl.markPackageOfflineReady(p1.id, true);

      final updated = ctrl.state.projects.firstWhere((p) => p.id == p1.id);
      expect(updated.drawingIds, equals(['dwg-1', 'dwg-2']));
      expect(updated.offlineStatus, equals(PackageOfflineStatus.offlineReady));

      ctrl.setSearchQuery('manifold');
      expect(ctrl.state.filteredProjects.length, equals(1));
      expect(ctrl.state.filteredProjects.first.id, equals(p1.id));

      await ctrl.deleteProject(p2.id);
      expect(ctrl.state.projects.length, equals(1));
      ctrl.dispose();
    });
  });

  group('Phase 3 - Field Sessions & Report Export', () {
    test('starts, tracks drawings, ends session, and generates Markdown report', () async {
      final ctrl = FieldSessionsController(_MemSessionRepo());
      final session = await ctrl.startSession(
        engineerName: 'Eng. Yadhukrishna',
        projectName: 'Unit 4 Piping',
        notes: 'Inspected valve rack north side.',
      );

      expect(ctrl.state.activeSession?.id, equals(session.id));
      await ctrl.recordDrawingVisited('dwg-101');
      await ctrl.recordDrawingVisited('dwg-101'); // no duplicate
      await ctrl.recordDrawingVisited('dwg-102');

      final active = ctrl.state.activeSession!;
      expect(active.drawingIds, equals(['dwg-101', 'dwg-102']));

      final report = active.toMarkdownReport(openIssuesCount: 3, totalDrawingsCount: 10);
      expect(report, contains('FIELDDRAW — FIELD SESSION REPORT'));
      expect(report, contains('Eng. Yadhukrishna'));
      expect(report, contains('Unit 4 Piping'));
      expect(report, contains('Drawings Touched:** 2'));

      await ctrl.endSession(active.id);
      expect(ctrl.state.activeSession, isNull);
      ctrl.dispose();
    });
  });

  group('Phase 3 - App Preferences', () {
    test('updates defaults and tracks last successful sync timestamp', () async {
      final ctrl = AppPreferencesController(null);
      expect(ctrl.state.defaultMeasurementUnit, equals(MeasurementUnit.mm));
      expect(ctrl.state.lastSyncAt, isNull);

      await ctrl.setEngineerName('Site Lead');
      await ctrl.setDefaultMeasurementUnit(MeasurementUnit.ftIn);
      await ctrl.setDefaultStylusOnly(true);
      await ctrl.setOfflineOnlyMode(true);
      await ctrl.markSynced(DateTime(2026, 12, 29, 21, 0));

      expect(ctrl.state.engineerName, equals('Site Lead'));
      expect(ctrl.state.defaultMeasurementUnit, equals(MeasurementUnit.ftIn));
      expect(ctrl.state.defaultStylusOnly, isTrue);
      expect(ctrl.state.offlineOnlyMode, isTrue);
      expect(ctrl.state.lastSyncAt, equals(DateTime(2026, 12, 29, 21, 0)));
      ctrl.dispose();
    });
  });
}
