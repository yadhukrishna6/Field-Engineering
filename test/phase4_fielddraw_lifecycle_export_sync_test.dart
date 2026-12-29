import 'package:flutter_test/flutter_test.dart';
import 'package:field_engineering/features/markup/data/local/offline_sync_queue.dart';
import 'package:field_engineering/features/markup/domain/models/drawing_file.dart';
import 'package:field_engineering/features/markup/domain/models/drawing_lifecycle.dart';
import 'package:field_engineering/features/markup/domain/models/field_change_item.dart';
import 'package:field_engineering/features/markup/domain/models/page_markup.dart';
import 'package:field_engineering/features/markup/domain/repositories/markup_repository.dart';
import 'package:field_engineering/features/markup/domain/utils/change_list_csv_exporter.dart';
import 'package:field_engineering/features/markup/presentation/controllers/markup_editor_controller.dart';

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
  group('Phase 4 - Approval Lifecycle & RBAC', () {
    test('readOnly flags and controlled seal permissions follow engineering integrity rules', () {
      expect(DrawingApprovalStatus.draft.isReadOnly, isFalse);
      expect(DrawingApprovalStatus.submittedForReview.isReadOnly, isTrue);
      expect(DrawingApprovalStatus.approved.isReadOnly, isTrue);
      expect(DrawingApprovalStatus.asBuilt.isReadOnly, isTrue);
      expect(DrawingApprovalStatus.rejected.isReadOnly, isFalse);
      expect(DrawingApprovalStatus.reopened.isReadOnly, isFalse);

      expect(UserRole.isControlledSeal('peSeal'), isTrue);
      expect(UserRole.isControlledSeal('qaQcSeal'), isTrue);
      expect(UserRole.isControlledSeal('jobNumber'), isFalse);

      expect(UserRole.fieldEngineer.canApplyControlledSeals, isFalse);
      expect(UserRole.reviewer.canApplyControlledSeals, isTrue);
      expect(UserRole.reviewer.canApproveOrReopen, isFalse);
      expect(UserRole.adminPe.canApproveOrReopen, isTrue);
    });
  });

  group('Phase 4 - Canvas Rotation', () {
    test('cycles sheet rotation 0 -> 1 -> 2 -> 3 -> 0 and resets cleanly', () {
      final dwg = DrawingFile(
        id: 'dwg-rot',
        name: 'ISO.pdf',
        fileType: 'PDF',
        pageCount: 1,
        localPath: '',
        createdAt: DateTime(2026),
      );
      final ctrl = MarkupEditorController(_MemRepo(), dwg);
      expect(ctrl.state.canvasQuarterTurns, equals(0));
      ctrl.rotateCanvasClockwise();
      expect(ctrl.state.canvasQuarterTurns, equals(1));
      ctrl.rotateCanvasClockwise();
      expect(ctrl.state.canvasQuarterTurns, equals(2));
      ctrl.rotateCanvasClockwise();
      expect(ctrl.state.canvasQuarterTurns, equals(3));
      ctrl.rotateCanvasClockwise();
      expect(ctrl.state.canvasQuarterTurns, equals(0));
      ctrl.rotateCanvasClockwise();
      ctrl.resetCanvasRotation();
      expect(ctrl.state.canvasQuarterTurns, equals(0));
      ctrl.dispose();
    });
  });

  group('Phase 4 - Export Distinction & Offline Sync Backoff', () {
    test('CSV and Markdown distinguish PROPOSED_REDLINE from APPROVED_CHANGE', () {
      final draftDrawing = DrawingFile(
        id: 'd1',
        name: 'ISO-1.pdf',
        drawingNumber: 'ISO-1',
        revision: 'REV 0',
        fileType: 'PDF',
        pageCount: 1,
        localPath: '',
        status: 'in_progress',
        createdAt: DateTime(2026),
      );
      final approvedDrawing = DrawingFile(
        id: 'd2',
        name: 'ISO-2.pdf',
        drawingNumber: 'ISO-2',
        revision: 'REV 1',
        fileType: 'PDF',
        pageCount: 1,
        localPath: '',
        status: 'approved',
        createdAt: DateTime(2026),
      );
      final changes = [
        FieldChangeItem(
          itemNumber: 1,
          id: 'c1',
          changeType: 'DELETE',
          description: 'Remove spool',
          author: 'Eng',
          timestamp: DateTime(2026, 12, 29, 10, 0),
          x: 0.2,
          y: 0.3,
        ),
      ];

      final draftCsv = ChangeListCsvExporter.generateCsv(drawing: draftDrawing, changes: changes);
      expect(draftCsv, contains('Approval_Class'));
      expect(draftCsv, contains('PROPOSED_REDLINE'));

      final approvedCsv = ChangeListCsvExporter.generateCsv(drawing: approvedDrawing, changes: changes);
      expect(approvedCsv, contains('APPROVED_CHANGE'));

      final md = ChangeListCsvExporter.generateSummaryMarkdown(drawing: draftDrawing, changes: changes);
      expect(md, contains('PROPOSED REDLINE'));
      expect(md, contains('| PROPOSED |'));
    });

    test('SyncQueueItem computes capped exponential backoff and preserves idempotency key', () {
      final baseTime = DateTime(2026, 12, 29, 12, 0, 0);
      final item = SyncQueueItem(
        id: 'op-123',
        entityType: SyncEntityType.pageMarkup,
        entityId: 'd1:1',
        action: SyncQueueAction.update,
        payloadJson: '{}',
        timestamp: baseTime,
        retryCount: 0,
      );

      expect(item.idempotencyKey, equals('op-123'));
      expect(SyncQueueItem.computeBackoffDelay(0), equals(const Duration(seconds: 2)));
      expect(SyncQueueItem.computeBackoffDelay(1), equals(const Duration(seconds: 4)));
      expect(SyncQueueItem.computeBackoffDelay(3), equals(const Duration(seconds: 16)));
      expect(SyncQueueItem.computeBackoffDelay(10), equals(const Duration(seconds: 300)));

      expect(item.canRetryNow(baseTime.add(const Duration(seconds: 1))), isFalse);
      expect(item.canRetryNow(baseTime.add(const Duration(seconds: 3))), isTrue);

      final retried = item.incrementRetry();
      expect(retried.retryCount, equals(1));
      expect(retried.idempotencyKey, equals('op-123'));

      final roundTrip = SyncQueueItem.fromJson(retried.toJson());
      expect(roundTrip.idempotencyKey, equals('op-123'));
      expect(roundTrip.retryCount, equals(1));
    });
  });
}
