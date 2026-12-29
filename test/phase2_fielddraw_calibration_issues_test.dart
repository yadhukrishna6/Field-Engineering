import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:field_engineering/core/theme/theme_controller.dart';
import 'package:field_engineering/features/markup/data/repositories/calibration_repository.dart';
import 'package:field_engineering/features/markup/data/repositories/field_issue_repository.dart';
import 'package:field_engineering/features/markup/domain/models/drawing_calibration.dart';
import 'package:field_engineering/features/markup/domain/models/drawing_file.dart';
import 'package:field_engineering/features/markup/domain/models/field_issue.dart';
import 'package:field_engineering/features/markup/domain/models/markup_layer.dart';
import 'package:field_engineering/features/markup/domain/models/page_markup.dart';
import 'package:field_engineering/features/markup/domain/models/point_2d.dart';
import 'package:field_engineering/features/markup/domain/repositories/markup_repository.dart';
import 'package:field_engineering/features/markup/presentation/controllers/field_issues_controller.dart';
import 'package:field_engineering/features/markup/presentation/controllers/markup_editor_controller.dart';
import 'package:field_engineering/features/markup/presentation/widgets/quick_notes_sheet.dart';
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
  final Map<String, DrawingCalibration> _store = {};
  @override
  Future<void> deleteCalibration(String drawingId, int pageNumber) async {
    _store.remove('$drawingId:$pageNumber');
  }
  @override
  Future<DrawingCalibration?> getCalibration(String drawingId, int pageNumber) async =>
      _store['$drawingId:$pageNumber'];
  @override
  Future<void> saveCalibration(DrawingCalibration calibration) async {
    _store['${calibration.drawingId}:${calibration.pageNumber}'] = calibration;
  }
}

class _MemIssueRepo implements FieldIssueRepository {
  final List<FieldIssue> _items = [];
  @override
  Future<void> deleteIssue(String id) async => _items.removeWhere((i) => i.id == id);
  @override
  Future<List<FieldIssue>> getAllIssues({String? drawingId}) async =>
      drawingId == null ? List.from(_items) : _items.where((i) => i.drawingId == drawingId).toList();
  @override
  Future<void> saveIssue(FieldIssue issue) async {
    _items.removeWhere((i) => i.id == issue.id);
    _items.insert(0, issue);
  }
}

void main() {
  final drawing = DrawingFile(
    id: 'dwg-p2',
    name: 'ISO-9001.pdf',
    fileType: 'PDF',
    pageCount: 2,
    localPath: '',
    createdAt: DateTime(2026),
  );

  group('Phase 2 - Drawing Calibration & Measurements', () {
    test('DrawingCalibration measures aspect-corrected distances accurately across units', () {
      final cal = DrawingCalibration(
        drawingId: 'dwg-p2',
        pageNumber: 1,
        pointA: const Point2D(0.1, 0.2),
        pointB: const Point2D(0.1, 0.4), // dy = 0.2
        realDistanceMm: 500.0,
        aspectRatio: 1.414,
        calibratedAt: DateTime(2026),
      );
      expect(cal.isValid, isTrue);
      final measured = cal.measureDistanceMm(const Point2D(0.5, 0.1), const Point2D(0.5, 0.5)); // dy = 0.4 -> 1000mm
      expect(measured, closeTo(1000.0, 0.01));

      expect(MeasurementUnit.m.formatFromMm(1000.0), equals('1.00 m'));
      expect(MeasurementUnit.mm.formatFromMm(500.0, precision: 0), equals('500 mm'));
      expect(MeasurementUnit.inch.toMm(10.0), closeTo(254.0, 0.01));

      final restored = DrawingCalibration.fromJson(cal.toJson());
      expect(restored.realDistanceMm, equals(500.0));
      expect(restored.measureDistanceMm(const Point2D(0.5, 0.1), const Point2D(0.5, 0.5)), closeTo(1000.0, 0.01));
    });

    test('Controller creates UNCALIBRATED dimension before calibration and calibrated dimension after', () async {
      final controller = MarkupEditorController(
        _MemMarkupRepo(),
        drawing,
        calibrationRepository: _MemCalRepo(),
      );

      final uncal = controller.addDimensionMeasurement(
        p1: const Point2D(0.1, 0.1),
        p2: const Point2D(0.1, 0.3),
      );
      expect(uncal, isNotNull);
      expect(uncal!.text, equals('UNCALIBRATED'));
      expect(uncal.layer, equals(MarkupLayer.measurements));
      expect(uncal.metadata?['calibrated'], isFalse);

      await controller.applyCalibration(
        pointA: const Point2D(0.2, 0.2),
        pointB: const Point2D(0.2, 0.4),
        realDistanceMm: 500.0,
      );
      controller.setMeasurementUnit(MeasurementUnit.mm);
      controller.setMeasurementPrecision(0);

      final calDim = controller.addDimensionMeasurement(
        p1: const Point2D(0.4, 0.1),
        p2: const Point2D(0.4, 0.5),
      );
      expect(calDim, isNotNull);
      expect(calDim!.text, equals('~1000 mm'));
      expect(calDim.value, closeTo(1000.0, 0.01));
      expect(calDim.metadata?['calibrated'], isTrue);

      await controller.clearCalibration();
      expect(controller.state.calibration, isNull);
      controller.dispose();
    });
  });

  group('Phase 2 - Numbered Callouts, Quick Notes & Photo Caption Editing', () {
    test('Sequential numbered callouts increment #001 -> #002 and quick notes include HOLD & CHECK DIMENSION', () {
      final controller = MarkupEditorController(
        _MemMarkupRepo(),
        drawing,
        calibrationRepository: _MemCalRepo(),
      );

      final c1 = controller.addNumberedCallout(target: const Point2D(0.3, 0.3), note: 'Valve leak');
      final c2 = controller.addNumberedCallout(target: const Point2D(0.5, 0.5));
      expect(c1!.metadata?['calloutRef'], equals('#001'));
      expect(c2!.metadata?['calloutRef'], equals('#002'));
      expect(c1.layer, equals(MarkupLayer.issues));
      expect(controller.state.nextCalloutRef, equals('#003'));

      expect(QuickNoteType.values.any((q) => q.label == 'HOLD'), isTrue);
      expect(QuickNoteType.values.any((q) => q.label == 'CHECK DIMENSION'), isTrue);
      controller.dispose();
    });

    test('Photo pin supports manual location fallback and caption editing', () {
      final controller = MarkupEditorController(
        _MemMarkupRepo(),
        drawing,
        calibrationRepository: _MemCalRepo(),
      );

      controller.addPhotoPin(
        x: 0.4,
        y: 0.4,
        base64Image: '',
        gps: null,
        caption: 'Initial caption',
        accuracy: 'Manual',
        locationDescription: 'Pipe Rack C, Bay 4',
        linkedIssueRef: '#001',
      );
      final pin = controller.state.annotations.first;
      expect(pin.gps, isNull);
      expect(pin.metadata?['locationDescription'], equals('Pipe Rack C, Bay 4'));
      expect(pin.metadata?['linkedIssueRef'], equals('#001'));

      controller.updateAnnotationCaption(pin.id, 'Updated weld caption');
      final updated = controller.state.annotations.first;
      expect(updated.text, equals('Updated weld caption'));
      expect(updated.metadata?['caption'], equals('Updated weld caption'));
      controller.dispose();
    });
  });

  group('Phase 2 - Field Issues & Properties Panel', () {
    test('FieldIssuesController creates, filters, updates status, and deletes issues', () async {
      final controller = FieldIssuesController(_MemIssueRepo());
      final i1 = await controller.createIssue(
        drawingId: 'dwg-p2',
        drawingName: 'ISO-9001.pdf',
        title: 'Flange gasket mismatch',
        priority: FieldIssuePriority.high,
        calloutRef: '#001',
        locationDescription: 'Station 4+200',
      );
      final i2 = await controller.createIssue(
        drawingId: 'dwg-other',
        drawingName: 'PID-102.pdf',
        title: 'Missing drain valve',
        priority: FieldIssuePriority.critical,
      );

      expect(i1.issueNumber, equals('ISS-001'));
      expect(i2.issueNumber, equals('ISS-002'));
      expect(controller.state.openCount, equals(2));

      await controller.updateIssueStatus(i1.id, FieldIssueStatus.verified);
      expect(controller.state.openCount, equals(1));

      controller.setStatusFilter(FieldIssueStatus.verified);
      expect(controller.state.filteredIssues.length, equals(1));
      expect(controller.state.filteredIssues.first.id, equals(i1.id));

      controller.setStatusFilter(null);
      controller.setSearchQuery('#001');
      expect(controller.state.filteredIssues.length, equals(1));

      await controller.deleteIssue(i2.id);
      expect(controller.state.issues.length, equals(1));
      controller.dispose();
    });

    testWidgets('ToolPropertiesPanel renders Measurement Settings for Measure tool', (tester) async {
      final controller = MarkupEditorController(
        _MemMarkupRepo(),
        drawing,
        calibrationRepository: _MemCalRepo(),
      );
      controller.selectTool(MarkupTool.measure);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(null)],
          child: MaterialApp(
            home: Scaffold(
              body: ToolPropertiesPanel(
                drawing: drawing,
                state: controller.state,
                controller: controller,
                onCollapseOrClose: () {},
                onOpenRevisionCompare: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('Measurement Settings'), findsOneWidget);
      expect(find.text('Not Calibrated'), findsOneWidget);
      expect(find.text('Calibrate 2 Points'), findsOneWidget);
      expect(find.text('DISPLAY UNIT'), findsOneWidget);
      controller.dispose();
    });
  });
}
