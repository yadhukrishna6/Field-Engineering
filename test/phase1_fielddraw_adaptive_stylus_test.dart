import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:field_engineering/core/theme/theme_controller.dart';
import 'package:field_engineering/features/markup/domain/models/annotation_item.dart';
import 'package:field_engineering/features/markup/domain/models/drawing_file.dart';
import 'package:field_engineering/features/markup/domain/models/markup_layer.dart';
import 'package:field_engineering/features/markup/domain/models/page_markup.dart';
import 'package:field_engineering/features/markup/domain/models/point_2d.dart';
import 'package:field_engineering/features/markup/domain/models/stylus_config.dart';
import 'package:field_engineering/features/markup/domain/repositories/markup_repository.dart';
import 'package:field_engineering/features/markup/presentation/controllers/markup_editor_controller.dart';
import 'package:field_engineering/features/markup/presentation/widgets/tool_properties_panel.dart';

class _MemRepo implements MarkupRepository {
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

void main() {
  final sampleDrawing = DrawingFile(
    id: 'dwg-phase1',
    name: 'ISO-3001-HC.pdf',
    drawingNumber: 'ISO-3001',
    revision: 'REV 1',
    fileType: 'PDF',
    pageCount: 3,
    localPath: '',
    createdAt: DateTime(2026),
  );

  group('Phase 1 - Active Stylus & Pressure Curve', () {
    test('Pressure curves modulate width predictably within safe bounds', () {
      expect(PressureCurve.linear.apply(0.5), closeTo(0.5, 0.001));
      expect(PressureCurve.soft.apply(0.5), greaterThan(0.5));
      expect(PressureCurve.firm.apply(0.5), lessThan(0.5));

      final lightWidth = PressureCurve.linear.modulateWidth(4.0, 0.0);
      final heavyWidth = PressureCurve.linear.modulateWidth(4.0, 1.0);
      expect(heavyWidth, greaterThan(lightWidth));
    });

    test('StylusConfig distinguishes inverted stylus and side button eraser', () {
      const invertedDown = PointerDownEvent(
        kind: PointerDeviceKind.invertedStylus,
        position: Offset(10, 10),
      );
      expect(StylusConfig.isEraserStylusEvent(invertedDown, buttonAsEraser: false), isTrue);

      const sideButton = PointerDownEvent(
        kind: PointerDeviceKind.stylus,
        buttons: kSecondaryStylusButton,
        position: Offset(10, 10),
      );
      expect(StylusConfig.isEraserStylusEvent(sideButton, buttonAsEraser: true), isTrue);
      expect(StylusConfig.isEraserStylusEvent(sideButton, buttonAsEraser: false), isFalse);

      const touch = PointerDownEvent(
        kind: PointerDeviceKind.touch,
        position: Offset(10, 10),
      );
      expect(StylusConfig.normalizePressure(touch), isNull);
    });

    test('Controller captures variable stylus pressures and persists JSON backward-compatibly', () {
      final controller = MarkupEditorController(_MemRepo(), sampleDrawing);
      controller.recordStylusSample(normalizedPressure: 0.45);
      expect(controller.state.stylusConfig.stylusHardwareDetected, isTrue);
      expect(controller.state.stylusConfig.variablePressureDetected, isTrue);

      controller.startStroke(const Point2D(0.1, 0.2), pressure: 0.25);
      controller.appendStrokePoint(const Point2D(0.15, 0.22), pressure: 0.50);
      controller.appendStrokePoint(const Point2D(0.22, 0.28), pressure: 0.85);
      controller.appendStrokePoint(const Point2D(0.30, 0.24), pressure: 0.60);
      controller.finishStroke();

      expect(controller.state.annotations.length, equals(1));
      final saved = controller.state.annotations.first;
      expect(saved.pointPressures, isNotNull);
      expect(saved.pointPressures!.length, equals(saved.points.length));

      // Round-trip JSON preserves pointPressures
      final json = saved.toJson();
      expect(json.containsKey('pointPressures'), isTrue);
      final restored = AnnotationItem.fromJson(json);
      expect(restored.pointPressures, equals(saved.pointPressures));

      // Legacy JSON without pointPressures still loads cleanly
      json.remove('pointPressures');
      final legacy = AnnotationItem.fromJson(json);
      expect(legacy.pointPressures, isNull);
      controller.dispose();
    });

    test('Panel state, drawer toggle, shape fill, and selected annotation layer update cleanly', () {
      final controller = MarkupEditorController(_MemRepo(), sampleDrawing);

      expect(controller.state.isRightPanelOpen, isTrue);
      controller.toggleRightPanel();
      expect(controller.state.isRightPanelOpen, isFalse);

      controller.setRightPanelTab(2);
      expect(controller.state.rightPanelTab, equals(2));
      expect(controller.state.isRightPanelOpen, isTrue);

      expect(controller.state.isPortraitToolDrawerOpen, isFalse);
      controller.togglePortraitToolDrawer();
      expect(controller.state.isPortraitToolDrawerOpen, isTrue);

      controller.toggleShapeFilled();
      expect(controller.state.shapeFilled, isTrue);

      controller.startStroke(const Point2D(0.2, 0.2));
      controller.appendStrokePoint(const Point2D(0.4, 0.4));
      controller.finishStroke();
      final annId = controller.state.annotations.first.id;
      controller.selectAnnotation(annId);
      controller.updateSelectedAnnotationLayer(MarkupLayer.issues);
      controller.updateSelectedAnnotationStrokeWidth(6.0);

      final updated = controller.state.annotations.first;
      expect(updated.layer, equals(MarkupLayer.issues));
      expect(updated.strokeWidth, equals(6.0));
      controller.dispose();
    });
  });

  group('Phase 1 - Context-Sensitive ToolPropertiesPanel', () {
    testWidgets('Shows Pen settings for Pen tool and Shape settings for Shapes tool', (tester) async {
      final controller = MarkupEditorController(_MemRepo(), sampleDrawing);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(null)],
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) {
                  return ToolPropertiesPanel(
                    drawing: sampleDrawing,
                    state: controller.state,
                    controller: controller,
                    onCollapseOrClose: () {},
                    onOpenRevisionCompare: () {},
                  );
                },
              ),
            ),
          ),
        ),
      );

      expect(find.text('Pen Settings'), findsOneWidget);
      expect(find.text('Pressure Sensitivity'), findsOneWidget);
      expect(find.text('Stylus Button = Eraser'), findsOneWidget);

      controller.selectTool(MarkupTool.shapes);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(null)],
          child: MaterialApp(
            home: Scaffold(
              body: ToolPropertiesPanel(
                drawing: sampleDrawing,
                state: controller.state,
                controller: controller,
                onCollapseOrClose: () {},
                onOpenRevisionCompare: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('Shape Settings'), findsOneWidget);
      expect(find.text('SHAPE TYPE'), findsOneWidget);
      expect(find.text('Pressure Sensitivity'), findsNothing);
      controller.dispose();
    });

    testWidgets('Info tab displays drawing metadata and stylus diagnostics', (tester) async {
      final controller = MarkupEditorController(_MemRepo(), sampleDrawing);
      controller.setRightPanelTab(2);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(null)],
          child: MaterialApp(
            home: Scaffold(
              body: ToolPropertiesPanel(
                drawing: sampleDrawing,
                state: controller.state,
                controller: controller,
                onCollapseOrClose: () {},
                onOpenRevisionCompare: () {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('Drawing Info'), findsOneWidget);
      expect(find.text('ISO-3001'), findsOneWidget);
      expect(find.text('REV 1'), findsOneWidget);
      expect(find.text('STYLUS DIAGNOSTICS'), findsOneWidget);
      controller.dispose();
    });
  });
}
