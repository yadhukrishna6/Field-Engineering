import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:printing/printing.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/api/api_endpoints.dart';
import '../../../../core/theme/glove_mode_controller.dart';
import '../../../../core/theme/theme_controller.dart';
import '../../../field_sessions/data/field_session_repository.dart';
import '../../domain/models/annotation_item.dart';
import '../../domain/models/drawing_file.dart';
import '../../domain/models/field_change_item.dart';
import '../../domain/models/markup_layer.dart';
import '../../domain/models/point_2d.dart';
import '../controllers/drawings_list_controller.dart';
import '../controllers/field_issues_controller.dart';
import '../controllers/markup_editor_controller.dart';
import '../widgets/add_label_sheet.dart';
import '../widgets/calibration_dialog.dart';
import '../widgets/change_list_sheet.dart';
import '../widgets/drawing_canvas_painter.dart';
import '../widgets/drawing_search_bar.dart';
import '../widgets/export_share_hub_sheet.dart';
import '../widgets/field_calculations_sheet.dart';
import '../widgets/field_issues_sheet.dart';
import '../widgets/font_selector_sheet.dart';
import '../widgets/layers_panel.dart';
import '../widgets/markup_bottom_toolbar.dart';
import '../widgets/minimap_view.dart';
import '../widgets/note_box_dialog.dart';
import '../widgets/pen_size_sheet.dart';
import '../widgets/photo_gps_pin_sheet.dart';
import '../widgets/photo_preview_dialog.dart';
import '../widgets/quick_notes_sheet.dart';
import '../widgets/revision_compare_viewer.dart';
import '../widgets/shapes_selection_popup.dart';
import '../widgets/snap_settings_chip.dart';
import '../widgets/stamps_sheet.dart';
import '../widgets/sync_status_chip.dart';
import '../widgets/theme_selector_modal.dart';
import '../widgets/tool_properties_panel.dart';
import '../widgets/wipe_lock_overlay.dart';
import '../../domain/models/stylus_config.dart';

class MarkupEditorScreen extends ConsumerStatefulWidget {
  final DrawingFile drawing;

  const MarkupEditorScreen({
    super.key,
    required this.drawing,
  });

  @override
  ConsumerState<MarkupEditorScreen> createState() => _MarkupEditorScreenState();
}

class _MarkupEditorScreenState extends ConsumerState<MarkupEditorScreen> {
  final TransformationController _transformationController = TransformationController();
  final GlobalKey _canvasKey = GlobalKey();

  Point2D? _pointerDownPoint;
  bool _isDraggingAnnotation = false;
  bool _isStylusEraserActive = false;
  int _activePointers = 0;
  late Widget _cachedBaseLayer;

  @override
  void initState() {
    super.initState();
    _transformationController.addListener(_onTransformChanged);
    _cachedBaseLayer = _buildBaseLayer(widget.drawing);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(fieldSessionsControllerProvider.notifier).recordDrawingVisited(widget.drawing.id);
      }
    });
  }

  @override
  void didUpdateWidget(covariant MarkupEditorScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.drawing.id != widget.drawing.id ||
        oldWidget.drawing.localPath != widget.drawing.localPath ||
        oldWidget.drawing.fileUrl != widget.drawing.fileUrl) {
      _cachedBaseLayer = _buildBaseLayer(widget.drawing);
    }
  }

  void _zoomBy(double factor) {
    final current = _transformationController.value.clone();
    final currentScale = current.getMaxScaleOnAxis();
    final targetScale = (currentScale * factor).clamp(0.5, 8.0);
    final applied = targetScale / currentScale;
    current.scale(applied);
    _transformationController.value = current;
  }

  void _onTransformChanged() {
    final scale = _transformationController.value.getMaxScaleOnAxis();
    ref.read(markupEditorControllerProvider(widget.drawing).notifier).setZoomLevel(scale);
  }

  Point2D _screenToPage(Offset globalPos) {
    final box = _canvasKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return const Point2D(0, 0);
    final local = box.globalToLocal(globalPos);
    return Point2D(
      (local.dx / box.size.width).clamp(0.0, 1.0),
      (local.dy / box.size.height).clamp(0.0, 1.0),
    );
  }

  void _handleResetZoom() {
    final currentScale = _transformationController.value.getMaxScaleOnAxis();
    if (currentScale > 1.2) {
      _transformationController.value = Matrix4.identity();
    } else {
      _transformationController.value = Matrix4.identity()..scale(2.2);
    }
  }

  void _showShapesPopup(BuildContext context, MarkupEditorState state, MarkupEditorController controller) {
    final themeState = ref.read(themeControllerProvider);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ShapesSelectionPopup(
        currentShape: state.selectedShape,
        isOutdoor: themeState.isOutdoorActive,
        isDarkOverride: themeState.isDarkActive,
        onSelectShape: (shape) => controller.selectShape(shape),
      ),
    );
  }

  void _showRevisionCompare(BuildContext context, MarkupEditorState state, bool isOutdoor, bool isDark) {
    RevisionCompareViewer.show(
      context,
      currentDrawing: widget.drawing,
      currentAnnotations: state.annotations,
      baseRevisionName: 'Rev 0 (Baseline)',
      compareRevisionName: widget.drawing.revision ?? 'Rev 1 (Field)',
      isOutdoor: isOutdoor,
      isDark: isDark,
    );
  }

  void _showJobNumberDialog(BuildContext context, MarkupEditorState state, MarkupEditorController controller) {
    final textController = TextEditingController(text: state.jobSuffix);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.tag_rounded, color: Color(0xFF1E88E5)),
            SizedBox(width: 8),
            Text('Job Number (Last 3 Digits)'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Job Prefix is standard for this project. Only the last 3 digits change per document.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.withOpacity(0.3)),
                  ),
                  child: Text(
                    state.jobPrefix,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'JetBrainsMono', fontSize: 15),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: textController,
                    keyboardType: TextInputType.number,
                    maxLength: 3,
                    autofocus: true,
                    style: const TextStyle(fontWeight: FontWeight.w900, fontFamily: 'JetBrainsMono', fontSize: 18),
                    decoration: const InputDecoration(
                      hintText: '001',
                      border: OutlineInputBorder(),
                      counterText: '',
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('+1 Next Job'),
                  onPressed: () {
                    final curr = int.tryParse(textController.text) ?? 1;
                    textController.text = (curr + 1).toString().padLeft(3, '0');
                  },
                ),
                Text(
                  'Full: ${state.jobPrefix}${textController.text}',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              controller.setJobSuffix(textController.text);
              Navigator.pop(ctx);
            },
            child: const Text('Save Job Number'),
          ),
        ],
      ),
    );
  }

  void _showChangeList(BuildContext context, MarkupEditorState state, bool isOutdoor, bool isDark) {
    ChangeListSheet.show(
      context,
      drawing: widget.drawing,
      annotations: state.annotations,
      isOutdoor: isOutdoor,
      isDark: isDark,
      onSelectChange: (item) {
        if (item.pageNumber != state.currentPage) {
          ref.read(markupEditorControllerProvider(widget.drawing).notifier).setPage(item.pageNumber);
        }
        final matrix = Matrix4.identity()
          ..scale(2.5)
          ..translate(-item.x * 400, -item.y * 300);
        _transformationController.value = matrix;
      },
      onExportPdf: () => _openExportHub(context, state, isOutdoor, isDark),
      onExportCsv: () => _openExportHub(context, state, isOutdoor, isDark),
    );
  }


  void _showFieldCalculations(BuildContext context, MarkupEditorState state, bool isOutdoor, bool isDark) {
    FieldCalculationsSheet.show(
      context,
      annotations: state.annotations,
      isOutdoor: isOutdoor,
      isDark: isDark,
    );
  }

  void _openExportHub(BuildContext context, MarkupEditorState state, bool isOutdoor, bool isDark) {
    final repo = ref.read(markupRepositoryProvider);
    final activeSession = ref.read(fieldSessionsControllerProvider).activeSession;
    final openIssues = ref.read(fieldIssuesControllerProvider).openCount;
    ExportShareHubSheet.show(
      context,
      drawing: widget.drawing,
      annotations: state.annotations,
      repository: repo,
      isOutdoor: isOutdoor,
      isDark: isDark,
      sessionReportMarkdown: activeSession?.toMarkdownReport(openIssuesCount: openIssues),
    );
  }

  @override
  void dispose() {
    _transformationController.removeListener(_onTransformChanged);
    _transformationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(markupEditorControllerProvider(widget.drawing));
    final controller = ref.read(markupEditorControllerProvider(widget.drawing).notifier);
    final themeState = ref.watch(themeControllerProvider);
    final gloveState = ref.watch(gloveModeProvider);

    final isOutdoor = themeState.isOutdoorActive;
    final isDark = themeState.isDarkActive;
    final isGlove = gloveState.isGloveMode;

    final backgroundColor = isOutdoor
        ? AppColors.outdoorBackground
        : (isDark ? AppColors.darkBackground : AppColors.lightBackground);
    final primaryColor = isOutdoor
        ? AppColors.outdoorPrimary
        : (isDark ? AppColors.darkPrimary : AppColors.lightPrimary);

    final screenWidth = MediaQuery.of(context).size.width;

    final changesCount = FieldChangeItem.extractChanges(state.annotations).length;
    final openIssuesCount = ref.watch(fieldIssuesControllerProvider).openCount;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true): () {
          if (state.canUndo) controller.undo();
        },
        const SingleActivator(LogicalKeyboardKey.keyZ, meta: true): () {
          if (state.canUndo) controller.undo();
        },
        const SingleActivator(LogicalKeyboardKey.keyY, control: true): () {
          if (state.canRedo) controller.redo();
        },
        const SingleActivator(LogicalKeyboardKey.keyY, meta: true): () {
          if (state.canRedo) controller.redo();
        },
        const SingleActivator(LogicalKeyboardKey.keyZ, control: true, shift: true): () {
          if (state.canRedo) controller.redo();
        },
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): () {
          controller.saveNow();
        },
        const SingleActivator(LogicalKeyboardKey.keyS, meta: true): () {
          controller.saveNow();
        },
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: backgroundColor,
          appBar: state.isFullscreen
          ? null
          : AppBar(
              titleSpacing: 0,
              title: Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            widget.drawing.name,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: isOutdoor ? 15 : 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (state.isApproved) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2E7D32),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'APPROVED',
                              style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      'Sheet ${state.currentPage}/${widget.drawing.pageCount} | ${state.currentUser}',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: isOutdoor ? 10 : 9.5,
                        fontWeight: FontWeight.w500,
                        color: isOutdoor ? AppColors.outdoorSecondaryText : null,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                // 1. Undo Button (Ctrl+Z)
                IconButton(
                  icon: const Icon(Icons.undo_rounded),
                  tooltip: 'Undo (Ctrl+Z)',
                  onPressed: state.canUndo ? () => controller.undo() : null,
                ),

                // 2. Redo Button (Ctrl+Y)
                IconButton(
                  icon: const Icon(Icons.redo_rounded),
                  tooltip: 'Redo (Ctrl+Y / Ctrl+Shift+Z)',
                  onPressed: state.canRedo ? () => controller.redo() : null,
                ),

                // 3. Structured Change List (# Callouts)
                IconButton(
                  icon: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(Icons.format_list_numbered_rounded, color: primaryColor),
                      if (changesCount > 0)
                        Positioned(
                          right: -4,
                          top: -4,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: const BoxDecoration(
                              color: Color(0xFFD03A33),
                              shape: BoxShape.circle,
                            ),
                            constraints: const BoxConstraints(minWidth: 14, minHeight: 14),
                            child: Text(
                              '$changesCount',
                              style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                    ],
                  ),
                  tooltip: 'Structured Change List (Phase E)',
                  onPressed: () => _showChangeList(context, state, isOutdoor, isDark),
                ),

                // 4. In-Drawing Text Search (Phase C)
                IconButton(
                  icon: Icon(
                    state.isSearchOpen ? Icons.search_off_rounded : Icons.search_rounded,
                    color: state.isSearchOpen ? Colors.amber : primaryColor,
                  ),
                  tooltip: 'Search Drawing Text (Phase C)',
                  onPressed: () => controller.toggleSearch(),
                ),

                // 5. Calculations & Quantities (Phase F)
                IconButton(
                  icon: Icon(Icons.calculate_rounded, color: primaryColor),
                  tooltip: 'Field Calculations & Quantities (Phase F)',
                  onPressed: () => _showFieldCalculations(context, state, isOutdoor, isDark),
                ),

                // 5b. Field Issues (Phase 2)
                IconButton(
                  icon: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(Icons.report_problem_outlined, color: primaryColor),
                      if (openIssuesCount > 0)
                        Positioned(
                          right: -4,
                          top: -4,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: const BoxDecoration(
                              color: Color(0xFFE06A26),
                              shape: BoxShape.circle,
                            ),
                            constraints: const BoxConstraints(minWidth: 14, minHeight: 14),
                            child: Text(
                              '$openIssuesCount',
                              style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                    ],
                  ),
                  tooltip: 'Field Issues',
                  onPressed: () => FieldIssuesSheet.show(
                    context,
                    currentDrawing: widget.drawing,
                    currentPage: state.currentPage,
                    isOutdoor: isOutdoor,
                    isDark: isDark,
                    onJumpToIssue: (issue) {
                      if (issue.drawingId == widget.drawing.id &&
                          issue.pageNumber != state.currentPage) {
                        controller.setPage(issue.pageNumber);
                      }
                      if (issue.x != null && issue.y != null) {
                        _transformationController.value = Matrix4.identity()
                          ..scale(2.5)
                          ..translate(-issue.x! * 400, -issue.y! * 300);
                      }
                    },
                  ),
                ),

                // 6. Wide Screen Direct Actions (if width >= 950px) or Overflow Menu
                if (screenWidth >= 950) ...[
                  if (widget.drawing.pageCount > 1) ...[
                    IconButton(
                      icon: const Icon(Icons.chevron_left_rounded),
                      tooltip: 'Previous Sheet',
                      onPressed: state.currentPage > 1 ? () => controller.setPage(state.currentPage - 1) : null,
                    ),
                    Center(
                      child: Text(
                        '${state.currentPage}/${widget.drawing.pageCount}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right_rounded),
                      tooltip: 'Next Sheet',
                      onPressed: state.currentPage < widget.drawing.pageCount ? () => controller.setPage(state.currentPage + 1) : null,
                    ),
                  ],
                  IconButton(
                    icon: Icon(Icons.compare_arrows_rounded, color: primaryColor),
                    tooltip: 'Compare Revisions Overlay (Phase D)',
                    onPressed: () => _showRevisionCompare(context, state, isOutdoor, isDark),
                  ),
                  IconButton(
                    icon: Icon(
                      state.isWipeLocked ? Icons.lock_rounded : Icons.lock_outline_rounded,
                      color: state.isWipeLocked ? Colors.amber : primaryColor,
                    ),
                    tooltip: 'Wipe Lock',
                    onPressed: () => controller.toggleWipeLock(),
                  ),
                  IconButton(
                    icon: Icon(Icons.palette_outlined, color: primaryColor),
                    tooltip: 'Display Theme',
                    onPressed: () => ThemeSelectorModal.show(context),
                  ),
                  IconButton(
                    icon: Icon(Icons.share_rounded, color: primaryColor),
                    tooltip: 'Export & Hand-off Hub',
                    onPressed: () => _openExportHub(context, state, isOutdoor, isDark),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4),
                    child: Center(child: SyncStatusChip()),
                  ),
                ] else ...[
                  PopupMenuButton<String>(
                    icon: Icon(Icons.more_vert_rounded, color: primaryColor),
                    tooltip: 'More Actions',
                    onSelected: (val) {
                      switch (val) {
                        case 'export':
                          _openExportHub(context, state, isOutdoor, isDark);
                          break;
                        case 'compare':
                          _showRevisionCompare(context, state, isOutdoor, isDark);
                          break;
                        case 'wipeLock':
                          controller.toggleWipeLock();
                          break;
                        case 'theme':
                          ThemeSelectorModal.show(context);
                          break;
                        case 'prevPage':
                          if (state.currentPage > 1) controller.setPage(state.currentPage - 1);
                          break;
                        case 'nextPage':
                          if (state.currentPage < widget.drawing.pageCount) controller.setPage(state.currentPage + 1);
                          break;
                      }
                    },
                    itemBuilder: (ctx) => [
                      if (widget.drawing.pageCount > 1) ...[
                        PopupMenuItem(
                          value: 'prevPage',
                          enabled: state.currentPage > 1,
                          child: Text('Previous Sheet (${state.currentPage - 1})'),
                        ),
                        PopupMenuItem(
                          value: 'nextPage',
                          enabled: state.currentPage < widget.drawing.pageCount,
                          child: Text('Next Sheet (${state.currentPage + 1})'),
                        ),
                        const PopupMenuDivider(),
                      ],
                      const PopupMenuItem(
                        value: 'export',
                        child: Row(
                          children: [
                            Icon(Icons.share_rounded, size: 18),
                            SizedBox(width: 8),
                            Text('Export & Hand-off Hub'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'compare',
                        child: Row(
                          children: [
                            Icon(Icons.compare_arrows_rounded, size: 18),
                            SizedBox(width: 8),
                            Text('Revision Compare Overlay'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'wipeLock',
                        child: Row(
                          children: [
                            Icon(state.isWipeLocked ? Icons.lock_open_rounded : Icons.lock_rounded, size: 18),
                            const SizedBox(width: 8),
                            Text(state.isWipeLocked ? 'Unlock Canvas' : 'Wipe Lock Canvas'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'theme',
                        child: Row(
                          children: [
                            Icon(Icons.palette_outlined, size: 18),
                            SizedBox(width: 8),
                            Text('Display Theme'),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],

                // 7. Full Canvas Mode Toggle
                IconButton(
                  icon: Icon(
                    state.isFullscreen ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
                    color: state.isFullscreen ? primaryColor : null,
                  ),
                  tooltip: state.isFullscreen ? 'Exit Full Canvas' : 'Full Canvas Mode',
                  onPressed: () => controller.toggleFullscreen(),
                ),

                // 8. Save Markups
                IconButton(
                  icon: const Icon(Icons.save_rounded),
                  tooltip: 'Save Markups (Ctrl+S)',
                  onPressed: () => controller.saveNow(),
                ),
              ],
            ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isLandscapeTablet =
              constraints.maxWidth >= 768 && constraints.maxWidth > constraints.maxHeight;
          final showLeftRail = isLandscapeTablet && !state.isFullscreen;
          final showRightPanel = isLandscapeTablet && !state.isFullscreen && state.isRightPanelOpen;

          return Column(
            children: [
          // Phase D: Read-Only Approved Banner
          if (state.isReadOnly && !state.isFullscreen)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              color: const Color(0xFFFFF3E0),
              child: Row(
                children: [
                  const Icon(Icons.lock_rounded, color: Color(0xFFE65100), size: 18),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'DRAWING IS APPROVED (READ-ONLY) — Office-approved revision is locked against field edits.',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFE65100),
                      ),
                    ),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFFE65100),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    ),
                    icon: const Icon(Icons.admin_panel_settings_rounded, size: 16),
                    label: const Text('Admin Reopen', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    onPressed: () {
                      showDialog(
                        context: context,
                        builder: (ctx) => AlertDialog(
                          title: const Text('Admin Reopen Drawing'),
                          content: const Text('Unlock approved drawing for field engineering revision?'),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(),
                              child: const Text('Cancel'),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF08605B), foregroundColor: Colors.white),
                              onPressed: () {
                                Navigator.of(ctx).pop();
                                controller.reopenDrawing();
                              },
                              child: const Text('Reopen & Unlock'),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),

          Expanded(
            child: Row(
              children: [
                // Left Tool Rail (Landscape Tablet)
                if (showLeftRail)
                  _buildLeftToolRail(context, state, controller, isOutdoor, isDark, isGlove),

                // Main Canvas Area with Overlays (consumes all remaining space)
                Expanded(
                  child: Stack(
                    children: [
                      // Interactive Drawing Canvas (White paper in ALL themes)
                      Positioned.fill(
                        child: _buildCanvasArea(state, controller, isDark, isOutdoor, gloveState.tapDistanceThreshold),
                      ),

                      // Top-Left Smart Snap Chip (Outdoor-aware)
                      if (!state.isFullscreen)
                        Positioned(
                          left: 12,
                          top: 12,
                          child: SnapSettingsChip(
                            snapConfig: state.snapConfig,
                            isOutdoor: isOutdoor,
                            isDarkOverride: isDark,
                            onConfigChanged: (cfg) => controller.setSnapConfig(cfg),
                          ),
                        ),

                      // Landscape Right Panel Re-open Pill when collapsed
                      if (isLandscapeTablet && !state.isFullscreen && !state.isRightPanelOpen)
                        Positioned(
                          right: 12,
                          top: 12,
                          child: Material(
                            elevation: 4,
                            borderRadius: BorderRadius.circular(20),
                            color: isOutdoor
                                ? AppColors.outdoorSurface
                                : (isDark ? AppColors.darkSurface : AppColors.lightSurface),
                            child: InkWell(
                              onTap: () => controller.toggleRightPanel(),
                              borderRadius: BorderRadius.circular(20),
                              child: Container(
                                constraints: BoxConstraints(minHeight: isGlove ? 56 : 38),
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: primaryColor, width: isOutdoor ? 1.6 : 1.2),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.tune_rounded, size: isGlove ? 22 : 16, color: primaryColor),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Properties',
                                      style: TextStyle(
                                        fontSize: isOutdoor ? 12 : 11,
                                        fontWeight: FontWeight.bold,
                                        color: primaryColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),

                      // Full Canvas Mode Floating Exit Pill
                      if (state.isFullscreen)
                        Positioned(
                          right: 12,
                          top: 12,
                          child: Material(
                            elevation: 6,
                            borderRadius: BorderRadius.circular(24),
                            color: primaryColor,
                            child: InkWell(
                              onTap: () => controller.toggleFullscreen(),
                              borderRadius: BorderRadius.circular(24),
                              child: Container(
                                constraints: BoxConstraints(minHeight: isGlove ? 56 : 42),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.fullscreen_exit_rounded, size: 20, color: Colors.white),
                                    SizedBox(width: 6),
                                    Text(
                                      'Exit Full Canvas',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),

                      // Portrait Floating Quick Actions (Settings / Layers / Drawer / Undo)
                      if (!isLandscapeTablet && !state.isFullscreen)
                        Positioned(
                          right: 12,
                          top: 12,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildQuickActionFab(
                                icon: Icons.tune_rounded,
                                tooltip: 'Tool Settings',
                                isOutdoor: isOutdoor,
                                isDark: isDark,
                                isGlove: isGlove,
                                primaryColor: primaryColor,
                                onTap: () {
                                  controller.setRightPanelTab(0);
                                  ToolPropertiesPanel.showAsBottomSheet(
                                    context,
                                    drawing: widget.drawing,
                                    state: state,
                                    controller: controller,
                                    onOpenRevisionCompare: () =>
                                        _showRevisionCompare(context, state, isOutdoor, isDark),
                                    onEditJobNumber: () =>
                                        _showJobNumberDialog(context, state, controller),
                                  );
                                },
                              ),
                              const SizedBox(height: 8),
                              _buildQuickActionFab(
                                icon: Icons.layers_rounded,
                                tooltip: 'Layers & Authors',
                                isOutdoor: isOutdoor,
                                isDark: isDark,
                                isGlove: isGlove,
                                primaryColor: primaryColor,
                                onTap: () {
                                  controller.setRightPanelTab(1);
                                  ToolPropertiesPanel.showAsBottomSheet(
                                    context,
                                    drawing: widget.drawing,
                                    state: state,
                                    controller: controller,
                                    onOpenRevisionCompare: () =>
                                        _showRevisionCompare(context, state, isOutdoor, isDark),
                                    onEditJobNumber: () =>
                                        _showJobNumberDialog(context, state, controller),
                                  );
                                },
                              ),
                              const SizedBox(height: 8),
                              _buildQuickActionFab(
                                icon: Icons.fullscreen_rounded,
                                tooltip: 'Full Canvas Mode',
                                isOutdoor: isOutdoor,
                                isDark: isDark,
                                isGlove: isGlove,
                                primaryColor: primaryColor,
                                onTap: () => controller.toggleFullscreen(),
                              ),
                            ],
                          ),
                        ),

                      // Floating Layers Panel (only when toggled via bottom bar in portrait or when right panel is collapsed)
                      if (state.isLayersPanelOpen && !showRightPanel && !state.isFullscreen)
                        Positioned(
                          right: 12,
                          top: 62,
                          child: LayersPanel(
                            isOutdoorOverride: isOutdoor,
                            isDarkOverride: isDark,
                            layerVisibility: state.layerVisibility,
                            conflictCopies: state.conflictCopies,
                            availableAuthors: state.availableAuthors,
                            visibleAuthorFilters: state.visibleAuthorFilters,
                            onToggleLayer: (l) => controller.toggleLayer(l),
                            onToggleAuthor: (a) => controller.toggleAuthorFilter(a),
                            onShowAllAuthors: () => controller.setAllAuthorsVisible(),
                            onShowOnlyMine: () => controller.setOnlyCurrentUserVisible(),
                            currentUser: state.currentUser,
                            onRestoreConflictCopy: (id) => controller.restoreConflictCopy(id),
                            onOpenRevisionCompare: () => _showRevisionCompare(context, state, isOutdoor, isDark),
                            onClose: () => controller.toggleLayersPanel(),
                          ),
                        ),

                      // Bottom-Right Floating Minimap (Outdoor-aware)
                      Positioned(
                        right: 12,
                        bottom: 12,
                        child: MinimapView(
                          transformationController: _transformationController,
                          drawing: widget.drawing,
                          isOutdoor: isOutdoor,
                          isDarkOverride: isDark,
                          onResetZoom: _handleResetZoom,
                        ),
                      ),

                      // In-Drawing Text Search Overlay (Phase C)
                      if (state.isSearchOpen && !state.isFullscreen)
                        Positioned(
                          top: 12,
                          left: 60,
                          child: DrawingSearchBar(
                            tokens: widget.drawing.extractedTokens,
                            isOutdoor: isOutdoor,
                            isDark: isDark,
                            onSelectToken: (token) {
                              if (token.pageNumber != state.currentPage) {
                                controller.setPage(token.pageNumber);
                              }
                              controller.setSearchHighlight(token);
                              final matrix = Matrix4.identity()
                                ..scale(2.5)
                                ..translate(-token.x * 400, -token.y * 300);
                              _transformationController.value = matrix;
                            },
                            onClose: () => controller.toggleSearch(false),
                          ),
                        ),

                      // Wipe Lock Protection Overlay (Phase A)
                      if (state.isWipeLocked && !state.autoLockedDueToPalm)
                        Positioned.fill(
                          child: WipeLockOverlay(
                            isAutoLocked: state.autoLockedDueToPalm,
                            isOutdoor: isOutdoor,
                            isDark: isDark,
                            onUnlock: () => controller.unlockWipe(),
                          ),
                        ),
                    ],
                  ),
                ),

                // Right-Side Context-Sensitive Properties Panel (Landscape Tablet)
                if (showRightPanel)
                  ToolPropertiesPanel(
                    drawing: widget.drawing,
                    state: state,
                    controller: controller,
                    onCollapseOrClose: () => controller.toggleRightPanel(),
                    onOpenRevisionCompare: () =>
                        _showRevisionCompare(context, state, isOutdoor, isDark),
                    onEditJobNumber: () =>
                        _showJobNumberDialog(context, state, controller),
                  ),
              ],
            ),
          ),

          // Portrait / Phone Collapsible Tool Drawer
          if (!isLandscapeTablet && !state.isFullscreen)
            _buildPortraitToolDrawer(context, state, controller, isOutdoor, isDark, isGlove),

          // Bottom Bar (hidden in Full Canvas Mode)
          if (!state.isFullscreen)
            MarkupBottomToolbar(
              state: state,
              controller: controller,
              pageCount: widget.drawing.pageCount,
              onResetZoom: _handleResetZoom,
              onZoomIn: () => _zoomBy(1.25),
              onZoomOut: () => _zoomBy(0.8),
              onRotateCanvas: () => controller.rotateCanvasClockwise(),
              onToggleFullscreen: () => controller.toggleFullscreen(),
              onEditJobNumber: () => _showJobNumberDialog(context, state, controller),
            ),
        ],
          );
        },
      ),
    ),
  ),
);
  }

  Widget _buildLeftToolRail(
    BuildContext context,
    MarkupEditorState state,
    MarkupEditorController controller,
    bool isOutdoor,
    bool isDark,
    bool isGlove,
  ) {
    final surfaceColor = isOutdoor
        ? AppColors.outdoorSurface
        : (isDark ? AppColors.darkSurface : AppColors.lightSurface);
    final outlineColor = isOutdoor
        ? AppColors.outdoorOutline
        : (isDark ? AppColors.darkOutline : AppColors.lightOutline);
    final textColor = isOutdoor
        ? AppColors.outdoorText
        : (isDark ? AppColors.darkText : AppColors.lightText);
    final primaryColor = isOutdoor
        ? AppColors.outdoorPrimary
        : (isDark ? AppColors.darkPrimary : AppColors.lightPrimary);

    final tools = [
      {'tool': MarkupTool.pen, 'icon': Icons.edit_rounded, 'label': 'Pen'},
      {'tool': MarkupTool.marker, 'icon': Icons.border_color_rounded, 'label': 'Marker'},
      {'tool': MarkupTool.highlighter, 'icon': Icons.highlight_rounded, 'label': 'Highlighter'},
      {'tool': MarkupTool.text, 'icon': Icons.text_fields_rounded, 'label': 'Text'},
      {'tool': MarkupTool.quickNote, 'icon': Icons.bolt_rounded, 'label': 'Quick Note'},
      {'tool': MarkupTool.strikeOut, 'icon': Icons.strikethrough_s_rounded, 'label': 'Strike'},
      {'tool': MarkupTool.noteBox, 'icon': Icons.notes_rounded, 'label': 'Note Box'},
      {'tool': MarkupTool.stamp, 'icon': Icons.approval_rounded, 'label': 'Stamp'},
      {'tool': MarkupTool.photo, 'icon': Icons.photo_camera_rounded, 'label': 'Photo'},
      {'tool': MarkupTool.shapes, 'icon': Icons.category_rounded, 'label': 'Shapes'},
      {'tool': MarkupTool.measure, 'icon': Icons.straighten_rounded, 'label': 'Measure'},
      {'tool': MarkupTool.callout, 'icon': Icons.pin_drop_rounded, 'label': 'Callout'},
      {'tool': MarkupTool.eraser, 'icon': Icons.auto_fix_high_rounded, 'label': 'Eraser'},
    ];

    final targetHeight = isGlove ? 58.0 : (isOutdoor ? 52.0 : 46.0);
    final iconSize = isGlove ? 26.0 : (isOutdoor ? 24.0 : 22.0);

    return Container(
      width: isGlove ? 92 : (isOutdoor ? 86 : 78),
      decoration: BoxDecoration(
        color: surfaceColor,
        border: Border(right: BorderSide(color: outlineColor, width: isOutdoor ? 1.5 : 1.0)),
      ),
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: tools.map((t) {
          final tool = t['tool'] as MarkupTool;
          final isSelected = state.selectedTool == tool;

          return Padding(
            padding: EdgeInsets.symmetric(horizontal: isGlove ? 6 : (isOutdoor ? 6 : 8), vertical: 3),
            child: InkWell(
              onTap: () async {
                if (tool == MarkupTool.shapes) {
                  _showShapesPopup(context, state, controller);
                } else if (tool == MarkupTool.photo) {
                  controller.selectTool(MarkupTool.photo);
                } else if (tool == MarkupTool.quickNote) {
                  final chosen = await QuickNotesSheet.show(context, isOutdoor: isOutdoor, isDark: isDark);
                  if (chosen != null) {
                    controller.setQuickNoteType(chosen, isOutdoor);
                  } else {
                    controller.selectTool(MarkupTool.quickNote);
                  }
                } else if (tool == MarkupTool.stamp) {
                  final stamp = await StampsSheet.show(
                    context,
                    isOutdoor: isOutdoor,
                    isDark: isDark,
                    onApplyStandardSet: () => controller.applyStandardTitleBlockSealSet(),
                  );
                  if (stamp != null) {
                    controller.setStampType(stamp, isOutdoor);
                  } else {
                    controller.selectTool(MarkupTool.stamp);
                  }
                } else if ((tool == MarkupTool.pen ||
                        tool == MarkupTool.marker ||
                        tool == MarkupTool.highlighter) &&
                    state.selectedTool == tool) {
                  PenSizeSheet.show(
                    context,
                    initialWidth: state.activeStrokeWidth,
                    activeColor: state.activeColor,
                    isGloveMode: isGlove,
                    isDark: isDark,
                    isOutdoor: isOutdoor,
                    onWidthChanged: (width) => controller.setStrokeWidth(width),
                  );
                } else {
                  controller.selectTool(tool);
                }
              },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                constraints: BoxConstraints(minHeight: targetHeight),
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: isSelected ? primaryColor.withOpacity(0.18) : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected ? primaryColor : (isOutdoor ? outlineColor.withOpacity(0.3) : Colors.transparent),
                    width: isOutdoor ? 1.5 : 1.2,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      t['icon'] as IconData,
                      size: iconSize,
                      color: isSelected ? primaryColor : textColor,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      tool == MarkupTool.pen
                          ? 'Pen (${PenSizeSheet.formatSize(state.activeStrokeWidth)})'
                          : t['label'] as String,
                      style: TextStyle(
                        fontSize: isOutdoor ? 11 : 10,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        color: isSelected ? primaryColor : textColor,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildPhoneToolRail(
    BuildContext context,
    MarkupEditorState state,
    MarkupEditorController controller,
    bool isOutdoor,
    bool isDark,
    bool isGlove,
  ) {
    final surfaceColor = isOutdoor
        ? AppColors.outdoorSurface
        : (isDark ? AppColors.darkSurface : AppColors.lightSurface);
    final outlineColor = isOutdoor
        ? AppColors.outdoorOutline
        : (isDark ? AppColors.darkOutline : AppColors.lightOutline);
    final textColor = isOutdoor
        ? AppColors.outdoorText
        : (isDark ? AppColors.darkText : AppColors.lightText);
    final primaryColor = isOutdoor
        ? AppColors.outdoorPrimary
        : (isDark ? AppColors.darkPrimary : AppColors.lightPrimary);

    final tools = [
      {'tool': MarkupTool.pen, 'icon': Icons.edit_rounded, 'label': 'Pen'},
      {'tool': MarkupTool.marker, 'icon': Icons.border_color_rounded, 'label': 'Marker'},
      {'tool': MarkupTool.highlighter, 'icon': Icons.highlight_rounded, 'label': 'Highlighter'},
      {'tool': MarkupTool.text, 'icon': Icons.text_fields_rounded, 'label': 'Text'},
      {'tool': MarkupTool.quickNote, 'icon': Icons.bolt_rounded, 'label': 'Quick Note'},
      {'tool': MarkupTool.strikeOut, 'icon': Icons.strikethrough_s_rounded, 'label': 'Strike'},
      {'tool': MarkupTool.noteBox, 'icon': Icons.notes_rounded, 'label': 'Note Box'},
      {'tool': MarkupTool.stamp, 'icon': Icons.approval_rounded, 'label': 'Stamp'},
      {'tool': MarkupTool.photo, 'icon': Icons.photo_camera_rounded, 'label': 'Photo'},
      {'tool': MarkupTool.shapes, 'icon': Icons.category_rounded, 'label': 'Shapes'},
      {'tool': MarkupTool.measure, 'icon': Icons.straighten_rounded, 'label': 'Measure'},
      {'tool': MarkupTool.callout, 'icon': Icons.pin_drop_rounded, 'label': 'Callout'},
      {'tool': MarkupTool.eraser, 'icon': Icons.auto_fix_high_rounded, 'label': 'Eraser'},
    ];

    final targetHeight = isGlove ? 56.0 : (isOutdoor ? 50.0 : 44.0);

    return Container(
      height: targetHeight + 10,
      decoration: BoxDecoration(
        color: surfaceColor,
        border: Border(top: BorderSide(color: outlineColor, width: isOutdoor ? 1.5 : 1.0)),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        children: tools.map((t) {
          final tool = t['tool'] as MarkupTool;
          final isSelected = state.selectedTool == tool;

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: InkWell(
              onTap: () async {
                if (tool == MarkupTool.shapes) {
                  _showShapesPopup(context, state, controller);
                } else if (tool == MarkupTool.photo) {
                  controller.selectTool(MarkupTool.photo);
                } else if (tool == MarkupTool.quickNote) {
                  final chosen = await QuickNotesSheet.show(context, isOutdoor: isOutdoor, isDark: isDark);
                  if (chosen != null) {
                    controller.setQuickNoteType(chosen, isOutdoor);
                  } else {
                    controller.selectTool(MarkupTool.quickNote);
                  }
                } else if (tool == MarkupTool.stamp) {
                  final stamp = await StampsSheet.show(
                    context,
                    isOutdoor: isOutdoor,
                    isDark: isDark,
                    onApplyStandardSet: () => controller.applyStandardTitleBlockSealSet(),
                  );
                  if (stamp != null) {
                    controller.setStampType(stamp, isOutdoor);
                  } else {
                    controller.selectTool(MarkupTool.stamp);
                  }
                } else if ((tool == MarkupTool.pen ||
                        tool == MarkupTool.marker ||
                        tool == MarkupTool.highlighter) &&
                    state.selectedTool == tool) {
                  PenSizeSheet.show(
                    context,
                    initialWidth: state.activeStrokeWidth,
                    activeColor: state.activeColor,
                    isGloveMode: isGlove,
                    isDark: isDark,
                    isOutdoor: isOutdoor,
                    onWidthChanged: (width) => controller.setStrokeWidth(width),
                  );
                } else {
                  controller.selectTool(tool);
                }
              },
              borderRadius: BorderRadius.circular(8),
              child: Container(
                constraints: BoxConstraints(minWidth: isGlove ? 64 : 54, minHeight: targetHeight),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isSelected ? primaryColor.withOpacity(0.18) : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isSelected ? primaryColor : outlineColor.withOpacity(0.3),
                    width: isOutdoor ? 1.5 : 1.0,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(t['icon'] as IconData, size: isGlove ? 22 : 20, color: isSelected ? primaryColor : textColor),
                    const SizedBox(height: 2),
                    Text(
                      tool == MarkupTool.pen
                          ? 'Pen ${PenSizeSheet.formatSize(state.activeStrokeWidth)}'
                          : t['label'] as String,
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                        color: isSelected ? primaryColor : textColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildQuickActionFab({
    required IconData icon,
    required String tooltip,
    required bool isOutdoor,
    required bool isDark,
    required bool isGlove,
    required Color primaryColor,
    required VoidCallback onTap,
  }) {
    final surfaceColor = isOutdoor
        ? AppColors.outdoorSurface
        : (isDark ? AppColors.darkSurface : AppColors.lightSurface);
    final outlineColor = isOutdoor
        ? AppColors.outdoorOutline
        : (isDark ? AppColors.darkOutline : AppColors.lightOutline);
    final size = isGlove ? 56.0 : (isOutdoor ? 48.0 : 42.0);
    return Tooltip(
      message: tooltip,
      child: Material(
        elevation: 4,
        shape: const CircleBorder(),
        color: surfaceColor,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: isOutdoor ? primaryColor : outlineColor,
                width: isOutdoor ? 1.8 : 1.1,
              ),
            ),
            child: Icon(icon, size: isGlove ? 24 : 20, color: primaryColor),
          ),
        ),
      ),
    );
  }

  Widget _buildPortraitToolDrawer(
    BuildContext context,
    MarkupEditorState state,
    MarkupEditorController controller,
    bool isOutdoor,
    bool isDark,
    bool isGlove,
  ) {
    final surfaceColor = isOutdoor
        ? AppColors.outdoorSurface
        : (isDark ? AppColors.darkSurface : AppColors.lightSurface);
    final outlineColor = isOutdoor
        ? AppColors.outdoorOutline
        : (isDark ? AppColors.darkOutline : AppColors.lightOutline);
    final primaryColor = isOutdoor
        ? AppColors.outdoorPrimary
        : (isDark ? AppColors.darkPrimary : AppColors.lightPrimary);
    final textColor = isOutdoor
        ? AppColors.outdoorText
        : (isDark ? AppColors.darkText : AppColors.lightText);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Collapsible handle header
        InkWell(
          onTap: () => controller.togglePortraitToolDrawer(),
          child: Container(
            width: double.infinity,
            constraints: BoxConstraints(minHeight: isGlove ? 44 : 30),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            decoration: BoxDecoration(
              color: surfaceColor,
              border: Border(top: BorderSide(color: outlineColor, width: isOutdoor ? 1.5 : 1.0)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.handyman_rounded, size: 14, color: primaryColor),
                    const SizedBox(width: 6),
                    Text(
                      'Tools · ${state.selectedTool.name.toUpperCase()} (${PenSizeSheet.formatSize(state.activeStrokeWidth)})',
                      style: TextStyle(
                        fontSize: isOutdoor ? 11.5 : 10.5,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      state.isPortraitToolDrawerOpen ? 'Hide' : 'Show',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: primaryColor),
                    ),
                    Icon(
                      state.isPortraitToolDrawerOpen
                          ? Icons.keyboard_arrow_down_rounded
                          : Icons.keyboard_arrow_up_rounded,
                      size: 18,
                      color: primaryColor,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (state.isPortraitToolDrawerOpen)
          _buildPhoneToolRail(context, state, controller, isOutdoor, isDark, isGlove),
      ],
    );
  }

  Widget _buildCanvasArea(
    MarkupEditorState state,
    MarkupEditorController controller,
    bool isDark,
    bool isOutdoor,
    double tapTolerance,
  ) {
    final showOriginal = state.layerVisibility[MarkupLayer.originalDrawing] ?? true;
    final isLocked = state.isWipeLocked;

    return GestureDetector(
      onDoubleTap: isLocked ? null : _handleResetZoom,
      child: InteractiveViewer(
        transformationController: _transformationController,
        minScale: 0.5,
        maxScale: 8.0,
        boundaryMargin: const EdgeInsets.all(200),
        // In Stylus-Only / Palm Rejection mode, touch smoothly pans & zooms while active stylus draws.
        // In Touch Ink mode, 1-finger draws and 2-finger pinch zooms.
        panEnabled: !state.allowFingerDrawing && !isLocked,
        scaleEnabled: !isLocked,
        child: Center(
          child: RotatedBox(
            quarterTurns: state.canvasQuarterTurns,
            child: AspectRatio(
            aspectRatio: 1.414, // A3 Landscape proportion
            child: Listener(
              onPointerDown: (event) {
                if (isLocked) return;
                _activePointers++;
                if (_activePointers > 1) {
                  // Multi-touch: user is pinching/zooming with 2 fingers, cancel active stroke
                  controller.cancelStroke();
                  _isStylusEraserActive = false;
                  return;
                }

                final isStylusEvent = event.kind == PointerDeviceKind.stylus ||
                    event.kind == PointerDeviceKind.invertedStylus;
                final isStylusOrPointer = isStylusEvent ||
                    event.kind == PointerDeviceKind.mouse ||
                    event.kind == PointerDeviceKind.trackpad;

                if (!state.allowFingerDrawing && !isStylusOrPointer) {
                  return;
                }

                final normalizedPressure = isStylusEvent ? StylusConfig.normalizePressure(event) : null;
                if (isStylusEvent) {
                  controller.recordStylusSample(normalizedPressure: normalizedPressure);
                }

                final p = _screenToPage(event.position);
                _pointerDownPoint = p;

                // Hardware eraser end or stylus side button erases immediately
                if (StylusConfig.isEraserStylusEvent(
                  event,
                  buttonAsEraser: state.stylusConfig.stylusButtonAsEraser,
                )) {
                  _isStylusEraserActive = true;
                  if (!state.isReadOnly) controller.eraseAt(p);
                  return;
                }
                _isStylusEraserActive = false;

                // Check if user tapped an existing photoPin
                AnnotationItem? hitPhotoPin;
                for (final ann in state.annotations) {
                  if (ann.type == AnnotationType.photoPin && ann.points.isNotEmpty) {
                    final origin = ann.points.first;
                    final dist = (p.x - origin.x).abs() + (p.y - origin.y).abs();
                    if (dist < 0.04) {
                      hitPhotoPin = ann;
                      break;
                    }
                  }
                }

                if (hitPhotoPin != null) {
                  final themeState = ref.read(themeControllerProvider);
                  final photoAnn = hitPhotoPin;
                  PhotoPreviewDialog.show(
                    context,
                    annotation: photoAnn,
                    isOutdoor: themeState.isOutdoorActive,
                    isDark: themeState.isDarkActive,
                    canDelete: !state.isReadOnly,
                    onEditCaption: (newCaption) {
                      controller.updateAnnotationCaption(photoAnn.id, newCaption);
                    },
                    onDelete: () {
                      controller.selectAnnotation(photoAnn.id);
                      controller.deleteSelectedLabel();
                    },
                  );
                  return;
                }

                // Check if user tapped an existing numbered callout -> open linked Field Issues
                AnnotationItem? hitCallout;
                for (final ann in state.annotations) {
                  if (ann.type == AnnotationType.callout && ann.points.length >= 2) {
                    final boxOrigin = ann.points[1];
                    if ((p.x >= boxOrigin.x - 0.01 && p.x <= boxOrigin.x + 0.14 &&
                            p.y >= boxOrigin.y - 0.01 && p.y <= boxOrigin.y + 0.08) ||
                        ((p.x - ann.points[0].x).abs() + (p.y - ann.points[0].y).abs() < 0.03)) {
                      hitCallout = ann;
                      break;
                    }
                  }
                }
                if (hitCallout != null && state.selectedTool != MarkupTool.eraser) {
                  final themeState = ref.read(themeControllerProvider);
                  final refCode = hitCallout.metadata?['calloutRef']?.toString() ?? hitCallout.text;
                  FieldIssuesSheet.show(
                    context,
                    currentDrawing: widget.drawing,
                    currentPage: state.currentPage,
                    initialCalloutRef: refCode,
                    initialX: hitCallout.points.first.x,
                    initialY: hitCallout.points.first.y,
                    isOutdoor: themeState.isOutdoorActive,
                    isDark: themeState.isDarkActive,
                  );
                  return;
                }

                if (state.isReadOnly) return; // Prevent creating new markups in read-only mode

                if (state.selectedTool == MarkupTool.eraser) {
                  controller.eraseAt(p);
                } else if (state.selectedTool == MarkupTool.calibrate) {
                  final start = state.pendingCalibrationStart;
                  if (start == null) {
                    controller.setPendingCalibrationStart(p);
                  } else {
                    final themeState = ref.read(themeControllerProvider);
                    CalibrationDialog.show(
                      context,
                      initialUnit: state.activeMeasurementUnit,
                      isRasterDrawing: !widget.drawing.isPdf,
                      isOutdoor: themeState.isOutdoorActive,
                      isDark: themeState.isDarkActive,
                    ).then((result) {
                      if (result != null) {
                        controller.setMeasurementUnit(result.unit);
                        controller.applyCalibration(
                          pointA: start,
                          pointB: p,
                          realDistanceMm: result.realDistanceMm,
                        );
                      } else {
                        controller.setPendingCalibrationStart(null);
                      }
                    });
                  }
                } else if (state.selectedTool == MarkupTool.measure) {
                  final start = state.pendingMeasureStart;
                  if (start == null) {
                    controller.setPendingMeasureStart(p);
                  } else {
                    controller.addDimensionMeasurement(p1: start, p2: p);
                  }
                } else if (state.selectedTool == MarkupTool.callout) {
                  controller.addNumberedCallout(target: p);
                } else if (state.selectedTool == MarkupTool.photo) {
                  // Phase D & 2: Place Photo + GPS / Manual Location Pin
                  final themeState = ref.read(themeControllerProvider);
                  PhotoGpsPinSheet.show(
                    context,
                    isOutdoor: themeState.isOutdoorActive,
                    isDark: themeState.isDarkActive,
                  ).then((result) {
                    if (result != null) {
                      controller.addPhotoPin(
                        x: p.x,
                        y: p.y,
                        base64Image: result.base64Image,
                        gps: result.gps,
                        caption: result.caption,
                        accuracy: result.accuracy,
                        locationDescription: result.locationDescription,
                        linkedIssueRef: result.linkedIssueRef,
                      );
                    }
                  });
                } else if (state.selectedTool == MarkupTool.quickNote) {
                  // Phase B & C: One tap places standard quick-note with Tap-to-Attach (<= 24px)
                  final qType = state.activeQuickNoteType ?? QuickNoteType.delete;
                  final themeState = ref.read(themeControllerProvider);
                  final box = _canvasKey.currentContext?.findRenderObject() as RenderBox?;
                  final canvasSize = box?.size ?? const Size(800, 600);
                  final attachedTag = controller.findAttachedTagAt(p, canvasSize, thresholdPixels: 24.0);

                  controller.addQuickNote(
                    text: qType.label,
                    changeType: qType.changeType,
                    color: qType.getColor(themeState.isOutdoorActive),
                    x: p.x,
                    y: p.y,
                    attachedTag: attachedTag,
                  );
                } else if (state.selectedTool == MarkupTool.stamp) {
                  // Check if user tapped an existing stamp/seal to select/drag it
                  AnnotationItem? hitStamp;
                  for (int i = state.annotations.length - 1; i >= 0; i--) {
                    final a = state.annotations[i];
                    if (a.isConflictCopy || a.points.isEmpty) continue;
                    if (a.type == AnnotationType.stamp) {
                      final origin = a.points.first;
                      final code = a.metadata?['sealType'];
                      double w = 0.16;
                      double h = 0.08;
                      if (code == 'qaQcSeal' || code == 'peSeal') {
                        w = 0.11;
                        h = 0.11;
                      } else if (code == 'signature') {
                        w = 0.18;
                        h = 0.08;
                      }
                      if (p.x >= origin.x - 0.02 && p.x <= origin.x + w &&
                          p.y >= origin.y - 0.02 && p.y <= origin.y + h) {
                        hitStamp = a;
                        break;
                      }
                    }
                  }

                  if (hitStamp != null) {
                    controller.selectAnnotation(hitStamp.id);
                    _isDraggingAnnotation = true;
                  } else {
                    // Place new stamp / seal / signature
                    final sType = state.activeStampType ?? StampType.approved;
                    final themeState = ref.read(themeControllerProvider);
                    final placed = controller.addStamp(
                      stampTitle: sType.title,
                      color: sType.getColor(themeState.isOutdoorActive),
                      x: p.x,
                      y: p.y,
                      sealCode: sType.sealCode,
                    );
                    if (!placed && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Controlled seal requires Reviewer or Admin / Licensed PE role (current: ${state.userRole.displayName}). Update in Settings.',
                          ),
                          backgroundColor: Colors.redAccent,
                        ),
                      );
                    }
                  }
                } else if (state.selectedTool == MarkupTool.noteBox) {
                  // Phase B: Note box placement dialog
                  final themeState = ref.read(themeControllerProvider);
                  NoteBoxDialog.show(
                    context,
                    isOutdoor: themeState.isOutdoorActive,
                    isDark: themeState.isDarkActive,
                  ).then((text) {
                    if (text != null && text.isNotEmpty) {
                      controller.addNoteBox(text: text, x: p.x, y: p.y);
                    }
                  });
                } else if (state.selectedTool == MarkupTool.text) {
                  AnnotationItem? hitItem;
                  for (int i = state.annotations.length - 1; i >= 0; i--) {
                    final a = state.annotations[i];
                    if (a.isConflictCopy || a.points.isEmpty) continue;
                    if ((a.type == AnnotationType.text || a.type == AnnotationType.noteBox || a.type == AnnotationType.stamp) && a.points.isNotEmpty) {
                      final origin = a.points.first;
                      if (p.x >= origin.x - 0.04 && p.x <= origin.x + 0.22 &&
                          p.y >= origin.y - 0.04 && p.y <= origin.y + 0.12) {
                        hitItem = a;
                        break;
                      }
                    } else if (a.type == AnnotationType.stroke || a.type == AnnotationType.line || a.type == AnnotationType.marker) {
                      for (final pt in a.points) {
                        if ((p.x - pt.x).abs() < 0.025 && (p.y - pt.y).abs() < 0.025) {
                          hitItem = a;
                          break;
                        }
                      }
                      if (hitItem != null) break;
                    }
                  }

                  if (hitItem != null) {
                    controller.selectAnnotation(hitItem.id);
                    _isDraggingAnnotation = (hitItem.type == AnnotationType.text || hitItem.type == AnnotationType.stamp || hitItem.type == AnnotationType.noteBox);
                  } else {
                    controller.selectAnnotation(null);
                    _isDraggingAnnotation = false;
                  }
                } else {
                  controller.startStroke(p, pressure: normalizedPressure);
                }
              },
              onPointerMove: (event) {
                if (isLocked || state.isReadOnly) return;
                if (_activePointers > 1) return; // Ignore stroke updates while multi-touch zooming
                final isStylusEvent = event.kind == PointerDeviceKind.stylus ||
                    event.kind == PointerDeviceKind.invertedStylus;
                final isStylusOrPointer = isStylusEvent ||
                    event.kind == PointerDeviceKind.mouse ||
                    event.kind == PointerDeviceKind.trackpad;

                if (!state.allowFingerDrawing && !isStylusOrPointer) {
                  return;
                }

                final p = _screenToPage(event.position);

                if (_isStylusEraserActive || state.selectedTool == MarkupTool.eraser) {
                  controller.eraseAt(p);
                } else if (_isDraggingAnnotation && state.selectedAnnotationId != null) {
                  controller.moveAnnotation(state.selectedAnnotationId!, p);
                } else if (state.selectedTool != MarkupTool.quickNote &&
                           state.selectedTool != MarkupTool.stamp &&
                           state.selectedTool != MarkupTool.noteBox &&
                           state.selectedTool != MarkupTool.measure &&
                           state.selectedTool != MarkupTool.calibrate &&
                           state.selectedTool != MarkupTool.callout &&
                           state.selectedTool != MarkupTool.photo) {
                  final normalizedPressure = isStylusEvent ? StylusConfig.normalizePressure(event) : null;
                  if (isStylusEvent) {
                    controller.recordStylusSample(normalizedPressure: normalizedPressure);
                  }
                  controller.appendStrokePoint(p, pressure: normalizedPressure);
                }
              },
              onPointerUp: (event) {
                if (_activePointers > 0) _activePointers--;
                if (_activePointers > 0) return;
                if (_isStylusEraserActive) {
                  _isStylusEraserActive = false;
                  _pointerDownPoint = null;
                  return;
                }
                if (isLocked || state.isReadOnly) return;
                final p = _screenToPage(event.position);

                if (_isDraggingAnnotation) {
                  _isDraggingAnnotation = false;
                  controller.finishMoveLabel();
                } else if (state.selectedTool == MarkupTool.text) {
                  if (_pointerDownPoint != null) {
                    final dist = (p.x - _pointerDownPoint!.x).abs() + (p.y - _pointerDownPoint!.y).abs();
                    if (dist < tapTolerance && state.selectedAnnotationId == null) {
                      AddLabelSheet.show(
                        context,
                        initialColor: state.activeColor,
                        initialSize: state.activeLabelSize,
                        initialFontFamily: state.activeFontFamily,
                        initialAlignment: state.activeTextAlignment,
                        onConfirm: (text, size, color, fontFamily, alignment) {
                          controller.addLabel(
                            text: text,
                            x: p.x,
                            y: p.y,
                            size: size,
                            color: color,
                            fontFamily: fontFamily,
                            alignment: alignment,
                          );
                        },
                      );
                    }
                  }
                } else if (state.selectedTool != MarkupTool.eraser &&
                           state.selectedTool != MarkupTool.quickNote &&
                           state.selectedTool != MarkupTool.stamp &&
                           state.selectedTool != MarkupTool.noteBox &&
                           state.selectedTool != MarkupTool.measure &&
                           state.selectedTool != MarkupTool.calibrate &&
                           state.selectedTool != MarkupTool.callout &&
                           state.selectedTool != MarkupTool.photo) {
                  controller.finishStroke();
                }
                _pointerDownPoint = null;
              },
              onPointerCancel: (event) {
                if (_activePointers > 0) _activePointers--;
                if (_activePointers == 0) {
                  controller.cancelStroke();
                }
              },
              child: Container(
                key: _canvasKey,
                decoration: BoxDecoration(
                  color: AppColors.canvasPaper, // Stays pure white #FFFFFF in ALL themes
                  borderRadius: BorderRadius.circular(4),
                  boxShadow: const [
                    BoxShadow(color: Colors.black26, blurRadius: 12, offset: Offset(0, 4)),
                  ],
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Original Blueprint Layer (cached so tool/color/panel edits never reload the PDF)
                    if (showOriginal)
                      _cachedBaseLayer,

                    // Custom Vector Inking & Annotation Layer
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final size = Size(constraints.maxWidth, constraints.maxHeight);
                        AnnotationType currentToolType = AnnotationType.stroke;
                        if (state.selectedTool == MarkupTool.marker) currentToolType = AnnotationType.marker;
                        if (state.selectedTool == MarkupTool.highlighter) currentToolType = AnnotationType.highlighter;
                        if (state.selectedTool == MarkupTool.strikeOut) currentToolType = AnnotationType.strikeOut;
                        if (state.selectedTool == MarkupTool.shapes) currentToolType = state.selectedShape;

                        final selectedAnn = state.selectedAnnotationId != null
                            ? state.annotations.where((a) => a.id == state.selectedAnnotationId).firstOrNull
                            : null;

                        return Stack(
                          children: [
                            CustomPaint(
                              size: size,
                              painter: DrawingCanvasPainter(
                                annotations: state.annotations,
                                layerVisibility: state.layerVisibility,
                                selectedAnnotationId: state.selectedAnnotationId,
                                activeStrokePoints: state.activeStrokePoints,
                                activeStrokePressures: state.activeStrokePressures,
                                activeColor: state.activeColor,
                                activeStrokeWidth: state.activeStrokeWidth,
                                activeToolType: currentToolType,
                                snapGuideLine: state.snapGuideLine,
                                canvasSize: size,
                                searchHighlightToken: state.searchHighlightToken,
                                isAuthorVisible: (author) => state.isAuthorVisible(author),
                                usePressureForActiveStroke:
                                    state.stylusConfig.pressureSensitivityEnabled &&
                                    state.stylusConfig.variablePressureDetected,
                                pressureCurveTransform: state.stylusConfig.pressureCurve.apply,
                                pendingAnchorPoint: state.pendingCalibrationStart ??
                                    state.pendingMeasureStart,
                                pendingAnchorLabel: state.pendingCalibrationStart != null
                                    ? 'CAL A'
                                    : (state.pendingMeasureStart != null ? 'DIM A' : null),
                              ),
                            ),
                            // Floating Action Overlay for Selected Annotation
                            if (selectedAnn != null && selectedAnn.points.isNotEmpty)
                              _buildAnnotationActionOverlay(
                                context: context,
                                annotation: selectedAnn,
                                canvasSize: size,
                                controller: controller,
                                state: state,
                                isDark: isDark,
                                isOutdoor: isOutdoor,
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnnotationActionOverlay({
    required BuildContext context,
    required AnnotationItem annotation,
    required Size canvasSize,
    required MarkupEditorController controller,
    required MarkupEditorState state,
    required bool isDark,
    required bool isOutdoor,
  }) {
    final origin = annotation.points.first;
    final px = (origin.x * canvasSize.width).clamp(16.0, math.max(16.0, canvasSize.width - 250.0)).toDouble();
    final py = (origin.y * canvasSize.height - 46.0).clamp(8.0, math.max(8.0, canvasSize.height - 52.0)).toDouble();

    final surfaceColor = isOutdoor
        ? AppColors.outdoorSurface
        : (isDark ? AppColors.darkSurface : AppColors.lightSurface);
    final primaryColor = isOutdoor
        ? AppColors.outdoorPrimary
        : (isDark ? AppColors.darkPrimary : AppColors.lightPrimary);
    final textColor = isOutdoor
        ? AppColors.outdoorText
        : (isDark ? AppColors.darkText : AppColors.lightText);

    final isText = annotation.type == AnnotationType.text;
    final isStroke = annotation.type == AnnotationType.stroke || annotation.type == AnnotationType.marker;

    return Positioned(
      left: px,
      top: py,
      child: Material(
        elevation: 8,
        borderRadius: BorderRadius.circular(10),
        color: surfaceColor,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: primaryColor, width: 1.5),
            boxShadow: const [
              BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 3)),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isText) ...[
                // Edit Text Button
                InkWell(
                  onTap: () {
                    AddLabelSheet.show(
                      context,
                      initialColor: annotation.color,
                      initialSize: annotation.size ?? 'M',
                      initialFontFamily: annotation.metadata?['fontFamily'] ?? state.activeFontFamily,
                      initialAlignment: annotation.metadata?['alignment'] ?? state.activeTextAlignment,
                      initialText: annotation.text,
                      onConfirm: (text, size, color, fontFamily, alignment) {
                        controller.updateLabel(
                          annotationId: annotation.id,
                          text: text,
                          size: size,
                          color: color,
                          fontFamily: fontFamily,
                          alignment: alignment,
                        );
                      },
                    );
                  },
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.edit_rounded, size: 14, color: primaryColor),
                        const SizedBox(width: 4),
                        Text('Edit', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: textColor)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 4),

                // Font Button
                InkWell(
                  onTap: () {
                    FontSelectorSheet.show(
                      context,
                      activeFontId: annotation.metadata?['fontFamily'] ?? state.activeFontFamily,
                      activeAlignment: annotation.metadata?['alignment'] ?? state.activeTextAlignment,
                      isDark: isDark,
                      isOutdoor: isOutdoor,
                      onSelectFont: (fontId) => controller.setActiveFont(fontId),
                      onSelectAlignment: (alignment) => controller.setTextAlignment(alignment),
                    );
                  },
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.font_download_rounded, size: 14, color: primaryColor),
                        const SizedBox(width: 4),
                        Text('Font', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: textColor)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],

              if (isStroke) ...[
                // Convert Stroke to Aligned Downloaded Font
                InkWell(
                  onTap: () {
                    AddLabelSheet.show(
                      context,
                      initialColor: annotation.color,
                      initialSize: 'M',
                      initialFontFamily: state.activeFontFamily,
                      initialAlignment: state.activeTextAlignment,
                      initialText: 'SL6',
                      onConfirm: (text, size, color, fontFamily, alignment) {
                        controller.convertAnnotationToText(
                          annotationId: annotation.id,
                          text: text,
                          fontFamily: fontFamily,
                          alignment: alignment,
                          size: size,
                          color: color,
                        );
                      },
                    );
                  },
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.text_format_rounded, size: 14, color: primaryColor),
                        const SizedBox(width: 4),
                        Text('Align to Font (SL6)', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: primaryColor)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 4),
              ],

              // Delete Button
              if (!state.isReadOnly)
                InkWell(
                  onTap: () => controller.deleteSelectedLabel(),
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Icon(Icons.delete_outline_rounded, size: 16, color: Colors.redAccent.shade700),
                  ),
                ),

              // Close / Deselect Button
              InkWell(
                onTap: () => controller.selectAnnotation(null),
                borderRadius: BorderRadius.circular(6),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Icon(Icons.close_rounded, size: 16, color: Colors.grey),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBaseLayer(DrawingFile drawing) {
    return IgnorePointer(
      child: _buildBaseLayerContent(drawing),
    );
  }

  Widget _buildBaseLayerContent(DrawingFile drawing) {
    final path = drawing.localPath;
    final fileExists = !kIsWeb && path.isNotEmpty && File(path).existsSync();

    if (drawing.isPdf) {
      return PdfPreview(
        build: (format) async {
          if (!kIsWeb && fileExists) {
            try {
              return await File(path).readAsBytes();
            } catch (_) {}
          }
          if (drawing.fileUrl != null && drawing.fileUrl!.startsWith('data:')) {
            try {
              final b64 = drawing.fileUrl!.split(',').last;
              return base64Decode(b64);
            } catch (_) {}
          } else if (drawing.fileUrl != null && drawing.fileUrl!.isNotEmpty) {
            try {
              final url = ApiEndpoints.resolveUrl(drawing.fileUrl!);
              final res = await http.get(
                Uri.parse(url),
                headers: {
                  'Bypass-Tunnel-Reminder': 'true',
                  'Accept': 'application/pdf, application/octet-stream',
                },
              ).timeout(const Duration(seconds: 15));
              if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
                return res.bodyBytes;
              }
            } catch (_) {}
          }
          try {
            final bd = await rootBundle.load('assets/sample_drawings/pid_drawing_sample.pdf');
            return bd.buffer.asUint8List();
          } catch (_) {
            return Uint8List(0);
          }
        },
        useActions: false,
        canChangeOrientation: false,
        canChangePageFormat: false,
        canDebug: false,
        dynamicLayout: false,
        maxPageWidth: 1200,
        loadingWidget: const Center(
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        pdfFileName: '${drawing.name}.pdf',
      );
    } else {
      if (!kIsWeb && fileExists) {
        return Image.file(
          File(path),
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => _buildFallbackDrawing(drawing),
        );
      } else if (drawing.fileUrl != null && drawing.fileUrl!.startsWith('data:')) {
        try {
          final bytes = base64Decode(drawing.fileUrl!.split(',').last);
          return Image.memory(
            bytes,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => _buildFallbackDrawing(drawing),
          );
        } catch (_) {}
      } else if (drawing.fileUrl != null && drawing.fileUrl!.isNotEmpty) {
        final url = ApiEndpoints.resolveUrl(drawing.fileUrl!);
        return Image.network(
          url,
          fit: BoxFit.contain,
          headers: const {
            'Bypass-Tunnel-Reminder': 'true',
            'Accept': 'image/*, application/octet-stream',
          },
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return const Center(
              child: CircularProgressIndicator(strokeWidth: 2),
            );
          },
          errorBuilder: (_, __, ___) => _buildFallbackDrawing(drawing),
        );
      }
      return _buildFallbackDrawing(drawing);
    }
  }

  Widget _buildFallbackDrawing(DrawingFile drawing) {
    return Image.asset(
      'assets/sample_drawings/isometric_blueprint.jpg',
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => _buildBlueprintPlaceholder(),
    );
  }

  Widget _buildBlueprintPlaceholder() {
    return Container(
      color: Colors.white,
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.architecture_rounded, size: 64, color: Colors.blueGrey.withOpacity(0.3)),
            const SizedBox(height: 8),
            Text(
              'ISOMETRIC DRAWING - ${widget.drawing.name}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Colors.blueGrey.withOpacity(0.5),
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'DWG: ${widget.drawing.drawingNumber ?? "ISO-3001-HC"} | REV: ${widget.drawing.revision ?? "REV 0"}',
              style: TextStyle(
                fontSize: 10,
                color: Colors.blueGrey.withOpacity(0.4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
