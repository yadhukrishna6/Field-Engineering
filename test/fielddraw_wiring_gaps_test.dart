import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:field_engineering/core/theme/theme_controller.dart';
import 'package:field_engineering/features/field_sessions/data/field_session_repository.dart';
import 'package:field_engineering/features/field_sessions/domain/models/field_session.dart';
import 'package:field_engineering/features/markup/data/repositories/calibration_repository.dart';
import 'package:field_engineering/features/markup/domain/models/drawing_calibration.dart';
import 'package:field_engineering/features/markup/domain/models/drawing_file.dart';
import 'package:field_engineering/features/markup/domain/models/drawing_lifecycle.dart';
import 'package:field_engineering/features/markup/domain/models/page_markup.dart';
import 'package:field_engineering/features/markup/domain/repositories/markup_repository.dart';
import 'package:field_engineering/features/markup/presentation/controllers/markup_editor_controller.dart';
import 'package:field_engineering/features/markup/presentation/widgets/tool_properties_panel.dart';

class _MemMarkupRepo implements MarkupRepository {
  @override
  Future<void> deleteDrawing(String id) async {}
  @override
  Future<DrawingFile?> getDrawing(String id) async => null;
  @override
  Future<List<DrawingFile>> getDrawings() async => [];
  @override
  Future<PageMarkup> getPageMarkup(String drawingId, int pageNumber) async =>
      PageMarkup(drawingId: drawingId, pageNumber: pageNumber, strokes: const []);
  @override
  Future<DrawingFile> saveDrawing(DrawingFile drawing) async => drawing;
  @override
  Future<PageMarkup> savePageMarkup(PageMarkup markup) async => markup;
}

class _MemCalRepo implements CalibrationRepository {
  @override
  Future<void> deleteCalibration(String drawingId, int pageNumber) async {}
  @override
  Future<DrawingCalibration?> getCalibration(String drawingId, int pageNumber) async => null;
  @override
  Future<void> saveCalibration(DrawingCalibration calibration) async {}
}

class _MemAuditRepo implements FieldSessionRepository {
  final List<AuditLogEntry> logs = [];
  @override
  Future<void> appendAuditLog(AuditLogEntry entry) async => logs.insert(0, entry);
  @override
  Future<List<AuditLogEntry>> getAuditLogs(String drawingId) async =>
      logs.where((l) => l.drawingId == drawingId).toList();
  @override
  Future<List<FieldSession>> getSessions() async => [];
  @override
  Future<void> saveSession(FieldSession session) async {}
}

void main() {
  final drawing = DrawingFile(
    id: 'dwg-wire',
    name: 'ISO-WIRE.pdf',
    fileType: 'PDF',
    pageCount: 1,
    localPath: '',
    createdAt: DateTime(2026),
  );

  test('Settings defaults seed MarkupEditorController on open', () {
    final ctrl = MarkupEditorController(
      _MemMarkupRepo(),
      drawing,
      calibrationRepository: _MemCalRepo(),
      auditRepository: _MemAuditRepo(),
      initialUserName: 'Lead Inspector',
      initialUserRole: UserRole.reviewer,
      initialMeasurementUnit: MeasurementUnit.ftIn,
      initialStylusOnly: true,
      initialPressureEnabled: false,
    );

    expect(ctrl.state.currentUser, equals('Lead Inspector'));
    expect(ctrl.state.userRole, equals(UserRole.reviewer));
    expect(ctrl.state.isAdmin, isFalse);
    expect(ctrl.state.activeMeasurementUnit, equals(MeasurementUnit.ftIn));
    expect(ctrl.state.allowFingerDrawing, isFalse);
    expect(ctrl.state.stylusConfig.pressureSensitivityEnabled, isFalse);
    ctrl.dispose();
  });

  test('RBAC gates controlled seals and records automatic audit logs', () async {
    final auditRepo = _MemAuditRepo();
    final ctrl = MarkupEditorController(
      _MemMarkupRepo(),
      drawing,
      calibrationRepository: _MemCalRepo(),
      auditRepository: auditRepo,
      initialUserName: 'Site Tech',
      initialUserRole: UserRole.fieldEngineer,
    );

    // Controlled seal blocked for Field Engineer
    final blocked = ctrl.addStamp(
      stampTitle: 'LICENSED PE SEAL',
      color: const Color(0xFFB71C1C),
      x: 0.5,
      y: 0.5,
      sealCode: 'peSeal',
    );
    expect(blocked, isFalse);
    expect(ctrl.state.annotations, isEmpty);
    expect(ctrl.applyStandardTitleBlockSealSet(), isFalse);

    // Non-controlled status stamp allowed
    final statusOk = ctrl.addStamp(
      stampTitle: 'CONTROLLED COPY',
      color: const Color(0xFF185FA5),
      x: 0.3,
      y: 0.3,
      sealCode: 'jobNumber',
    );
    expect(statusOk, isTrue);
    expect(ctrl.state.annotations.length, equals(1));

    // Promote to Reviewer -> controlled seal now allowed
    ctrl.setUserRole(UserRole.reviewer);
    final sealOk = ctrl.addStamp(
      stampTitle: 'QA / QC APPROVED',
      color: const Color(0xFF1B5E20),
      x: 0.6,
      y: 0.6,
      sealCode: 'qaQcSeal',
    );
    expect(sealOk, isTrue);
    expect(ctrl.state.annotations.length, equals(2));

    await ctrl.saveNow();
    ctrl.reopenDrawing();
    await Future<void>.delayed(Duration.zero);

    final actions = auditRepo.logs.map((l) => l.action).toList();
    expect(actions, contains('SEAL_BLOCKED'));
    expect(actions, contains('STAMP_ADDED'));
    expect(actions, contains('ROLE_CHANGED'));
    expect(actions, contains('MARKUP_SAVED'));
    expect(actions, contains('DRAWING_REOPENED'));
    ctrl.dispose();
  });

  testWidgets('ToolPropertiesPanel Info tab displays Role and Audit Trail entries', (tester) async {
    final auditRepo = _MemAuditRepo();
    final ctrl = MarkupEditorController(
      _MemMarkupRepo(),
      drawing,
      calibrationRepository: _MemCalRepo(),
      auditRepository: auditRepo,
      initialUserName: 'PE Lead',
      initialUserRole: UserRole.adminPe,
    );
    ctrl.addStamp(
      stampTitle: 'LICENSED PE SEAL',
      color: const Color(0xFFB71C1C),
      x: 0.5,
      y: 0.5,
      sealCode: 'peSeal',
    );
    await tester.pump();
    ctrl.setRightPanelTab(2);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [sharedPreferencesProvider.overrideWithValue(null)],
        child: MaterialApp(
          home: Scaffold(
            body: ToolPropertiesPanel(
              drawing: drawing,
              state: ctrl.state,
              controller: ctrl,
              onCollapseOrClose: () {},
              onOpenRevisionCompare: () {},
            ),
          ),
        ),
      ),
    );

    await tester.pump();
    expect(find.text('Admin / Licensed PE'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('AUDIT TRAIL'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('AUDIT TRAIL'), findsOneWidget);
    expect(find.textContaining('STAMP_ADDED'), findsOneWidget);
    ctrl.dispose();
  });
}
