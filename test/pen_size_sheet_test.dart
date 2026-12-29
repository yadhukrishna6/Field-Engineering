import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:field_engineering/core/theme/theme_controller.dart';
import 'package:field_engineering/features/markup/domain/models/drawing_file.dart';
import 'package:field_engineering/features/markup/domain/models/page_markup.dart';
import 'package:field_engineering/features/markup/domain/repositories/markup_repository.dart';
import 'package:field_engineering/features/markup/presentation/controllers/markup_editor_controller.dart';
import 'package:field_engineering/features/markup/presentation/widgets/markup_bottom_toolbar.dart';
import 'package:field_engineering/features/markup/presentation/widgets/pen_size_sheet.dart';

class _FakeMarkupRepository implements MarkupRepository {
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
  group('PenSizeSheet helpers', () {
    test('formats integer and half-pixel sizes cleanly', () {
      expect(PenSizeSheet.formatSize(1.5), equals('1.5px'));
      expect(PenSizeSheet.formatSize(2.0), equals('2px'));
      expect(PenSizeSheet.formatSize(3.0), equals('3px'));
      expect(PenSizeSheet.formatSize(3.5), equals('3.5px'));
      expect(PenSizeSheet.formatSize(8.0), equals('8px'));
      expect(PenSizeSheet.formatSize(12.0), equals('12px'));
    });

    test('maps widths to human-readable thickness labels', () {
      expect(PenSizeSheet.labelForSize(1.5), equals('Fine'));
      expect(PenSizeSheet.labelForSize(2.0), equals('Thin'));
      expect(PenSizeSheet.labelForSize(4.0), equals('Medium'));
      expect(PenSizeSheet.labelForSize(8.0), equals('Thick'));
      expect(PenSizeSheet.labelForSize(12.0), equals('Heavy'));
    });
  });

  group('PenSizeSheet widget', () {
    testWidgets('shows current size badge and updates on preset tap', (tester) async {
      double? selectedWidth;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PenSizeSheet(
              initialWidth: 3.0,
              activeColor: const Color(0xFFD03A33),
              isGloveMode: false,
              isDark: false,
              isOutdoor: false,
              onWidthChanged: (w) => selectedWidth = w,
            ),
          ),
        ),
      );

      expect(find.text('Pen Size'), findsOneWidget);
      expect(find.text('3px · Medium'), findsOneWidget);

      await tester.tap(find.text('Thick'));
      await tester.pump();

      expect(selectedWidth, equals(8.0));
      expect(find.text('8px · Thick'), findsOneWidget);
    });

    testWidgets('enforces 4px minimum and disables sub-4px presets in glove mode', (tester) async {
      double? selectedWidth;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PenSizeSheet(
              initialWidth: 2.0,
              activeColor: const Color(0xFFD03A33),
              isGloveMode: true,
              isDark: false,
              isOutdoor: false,
              onWidthChanged: (w) => selectedWidth = w,
            ),
          ),
        ),
      );

      expect(find.text('4px · Medium'), findsOneWidget);
      expect(find.text('Glove Mode enforces a minimum pen size of 4px.'), findsOneWidget);

      await tester.tap(find.text('Thin'));
      await tester.pump();
      expect(selectedWidth, isNull);

      await tester.tap(find.text('Heavy'));
      await tester.pump();
      expect(selectedWidth, equals(12.0));
      expect(find.text('12px · Heavy'), findsOneWidget);
    });
  });

  testWidgets('MarkupBottomToolbar displays current pen size and opens PenSizeSheet', (tester) async {
    final drawing = DrawingFile(
      id: 'dwg-test',
      name: 'Test Sheet',
      localPath: '',
      fileType: 'pdf',
      pageCount: 1,
      createdAt: DateTime(2026),
    );
    final controller = MarkupEditorController(
      _FakeMarkupRepository(),
      drawing,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(null),
        ],
        child: MaterialApp(
          home: Scaffold(
            bottomNavigationBar: MarkupBottomToolbar(
              state: controller.state,
              controller: controller,
              onResetZoom: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('Pen: 3px'), findsOneWidget);

    await tester.ensureVisible(find.text('Pen: 3px'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pen: 3px'));
    await tester.pumpAndSettle();

    expect(find.byType(PenSizeSheet), findsOneWidget);
    await tester.tap(find.text('Thick'));
    await tester.pump();

    expect(controller.state.activeStrokeWidth, equals(8.0));
    controller.dispose();
  });
}
