import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/settings/app_preferences_controller.dart';
import '../../../field_sessions/data/field_session_repository.dart';
import '../../../field_sessions/domain/models/field_session.dart';
import '../../data/local/offline_sync_queue.dart';
import '../../data/repositories/calibration_repository.dart';
import '../../domain/models/annotation_item.dart';
import '../../domain/models/drawing_calibration.dart';
import '../../domain/models/drawing_file.dart';
import '../../domain/models/drawing_lifecycle.dart';
import '../../domain/models/drawing_text_token.dart';
import '../../domain/models/markup_layer.dart';
import '../../domain/models/page_markup.dart';
import '../../domain/models/point_2d.dart';
import '../../domain/models/snap_config.dart';
import '../../domain/models/stroke.dart';
import '../../domain/models/stylus_config.dart';
import '../../domain/models/text_label.dart';
import '../../domain/repositories/markup_repository.dart';
import '../../domain/utils/stroke_beautifier.dart';
import '../widgets/quick_notes_sheet.dart';
import '../widgets/stamps_sheet.dart';
import 'drawings_list_controller.dart';

enum MarkupTool {
  pen,
  marker,
  highlighter,
  text,
  quickNote,
  strikeOut,
  noteBox,
  stamp,
  shapes,
  measure,
  calibrate,
  callout,
  photo,
  voiceNote,
  more,
  eraser,
}

class MarkupEditorState {
  final int currentPage;
  final List<AnnotationItem> annotations;
  final MarkupTool selectedTool;
  final AnnotationType selectedShape;
  final QuickNoteType? activeQuickNoteType;
  final StampType? activeStampType;
  final Color activeColor;
  final double activeStrokeWidth;
  final String activeLabelSize;
  final MarkupLayer activeLayer;
  final Map<MarkupLayer, bool> layerVisibility;
  final SnapConfig snapConfig;
  final String? selectedAnnotationId;
  final bool isLayersPanelOpen;
  final bool isFullscreen;
  final double zoomLevel;
  final List<Point2D> activeStrokePoints;
  final List<double> activeStrokePressures;
  final List<Point2D>? snapGuideLine;
  final bool allowFingerDrawing;
  final StylusConfig stylusConfig;
  final bool isRightPanelOpen;
  final int rightPanelTab;
  final bool isPortraitToolDrawerOpen;
  final bool shapeFilled;
  final double shapeFillOpacity;
  final bool canUndo;
  final bool canRedo;
  final bool isAutosaving;
  final bool hasUnsavedChanges;
  final String? lastSavedTimestamp;
  final bool isWipeLocked;
  final bool autoLockedDueToPalm;
  final bool isGloveMode;

  // Phase C: In-drawing text search & highlights
  final bool isSearchOpen;
  final DrawingTextToken? searchHighlightToken;

  // Phase D: Review, Multi-User, Audit & Control
  final String currentUser;
  final UserRole userRole;
  final Set<String> visibleAuthorFilters;
  final bool isAdmin;
  final bool isApproved;
  final List<AuditLogEntry> auditLogs;

  // Job Number configuration (standard prefix + dynamic 3-digit suffix)
  final String jobPrefix;
  final String jobSuffix;

  // Font & Typography configuration (downloaded handwriting & CAD fonts)
  final String activeFontFamily;
  final String activeTextAlignment;

  // Phase 2: Drawing Calibration & Point-to-Point Measurements
  final DrawingCalibration? calibration;
  final MeasurementUnit activeMeasurementUnit;
  final int measurementPrecision;
  final Point2D? pendingMeasureStart;
  final Point2D? pendingCalibrationStart;
  final int canvasQuarterTurns;

  String get fullJobNumber => '$jobPrefix$jobSuffix';

  /// Next sequential numbered callout badge (e.g., #001, #002, #003).
  String get nextCalloutRef {
    int maxNum = 0;
    for (final a in annotations) {
      if (a.type == AnnotationType.callout) {
        final txt = a.metadata?['calloutRef']?.toString() ?? a.text ?? '';
        final match = RegExp(r'#(\d+)').firstMatch(txt);
        if (match != null) {
          final n = int.tryParse(match.group(1)!) ?? 0;
          if (n > maxNum) maxNum = n;
        }
      }
    }
    return '#${(maxNum + 1).toString().padLeft(3, '0')}';
  }

  const MarkupEditorState({
    this.currentPage = 1,
    this.annotations = const [],
    this.selectedTool = MarkupTool.pen,
    this.selectedShape = AnnotationType.line,
    this.activeQuickNoteType,
    this.activeStampType,
    this.activeColor = const Color(0xFFD03A33),
    this.activeStrokeWidth = 3.0,
    this.activeLabelSize = 'M',
    this.activeLayer = MarkupLayer.markups,
    this.layerVisibility = const {
      MarkupLayer.originalDrawing: true,
      MarkupLayer.markups: true,
      MarkupLayer.measurements: true,
      MarkupLayer.issues: true,
      MarkupLayer.photos: true,
      MarkupLayer.inspection: true,
      MarkupLayer.previousRevision: false,
    },
    this.snapConfig = const SnapConfig(isEnabled: true, axisSet: SnapAxisSet.isometric),
    this.selectedAnnotationId,
    this.isLayersPanelOpen = false,
    this.isFullscreen = false,
    this.zoomLevel = 1.0,
    this.activeStrokePoints = const [],
    this.activeStrokePressures = const [],
    this.snapGuideLine,
    this.allowFingerDrawing = true,
    this.stylusConfig = const StylusConfig(),
    this.isRightPanelOpen = true,
    this.rightPanelTab = 0,
    this.isPortraitToolDrawerOpen = false,
    this.shapeFilled = false,
    this.shapeFillOpacity = 0.14,
    this.canUndo = false,
    this.canRedo = false,
    this.isAutosaving = false,
    this.hasUnsavedChanges = false,
    this.lastSavedTimestamp,
    this.isWipeLocked = false,
    this.autoLockedDueToPalm = false,
    this.isGloveMode = false,
    this.isSearchOpen = false,
    this.searchHighlightToken,
    this.currentUser = 'Field Engineer',
    this.userRole = UserRole.fieldEngineer,
    this.visibleAuthorFilters = const {},
    this.isAdmin = false,
    this.isApproved = false,
    this.auditLogs = const [],
    this.jobPrefix = 'JOB-2026-',
    this.jobSuffix = '001',
    this.activeFontFamily = 'architectural',
    this.activeTextAlignment = 'left',
    this.calibration,
    this.activeMeasurementUnit = MeasurementUnit.mm,
    this.measurementPrecision = 1,
    this.pendingMeasureStart,
    this.pendingCalibrationStart,
    this.canvasQuarterTurns = 0,
  });

  bool get isReadOnly => isApproved && !isAdmin;

  bool isAuthorVisible(String? author) {
    if (visibleAuthorFilters.isEmpty) return true;
    if (author == null || author.isEmpty) return visibleAuthorFilters.contains(currentUser);
    return visibleAuthorFilters.contains(author);
  }

  List<String> get availableAuthors {
    final authors = <String>{currentUser};
    for (final a in annotations) {
      if (a.author != null && a.author!.isNotEmpty) {
        authors.add(a.author!);
      }
    }
    return authors.toList()..sort();
  }

  List<AnnotationItem> get visibleAnnotations =>
      annotations.where((a) => !a.isConflictCopy && (layerVisibility[a.layer] ?? true) && isAuthorVisible(a.author)).toList();

  List<AnnotationItem> get conflictCopies =>
      annotations.where((a) => a.isConflictCopy).toList();

  List<Stroke> get strokes => visibleAnnotations
      .where((a) => a.type != AnnotationType.text && a.type != AnnotationType.noteBox && a.type != AnnotationType.stamp && a.type != AnnotationType.photoPin)
      .map((a) => Stroke(points: a.points, color: a.color, strokeWidth: a.strokeWidth))
      .toList();

  List<TextLabel> get labels => visibleAnnotations
      .where((a) => a.type == AnnotationType.text || a.type == AnnotationType.noteBox)
      .map((a) => TextLabel(
            id: a.id,
            text: a.text ?? '',
            x: a.points.isNotEmpty ? a.points.first.x : 0.0,
            y: a.points.isNotEmpty ? a.points.first.y : 0.0,
            size: a.size ?? 'M',
            color: a.color,
          ))
      .toList();

  String? get selectedLabelId => selectedAnnotationId;

  MarkupEditorState copyWith({
    int? currentPage,
    List<AnnotationItem>? annotations,
    MarkupTool? selectedTool,
    AnnotationType? selectedShape,
    QuickNoteType? activeQuickNoteType,
    StampType? activeStampType,
    Color? activeColor,
    double? activeStrokeWidth,
    String? activeLabelSize,
    MarkupLayer? activeLayer,
    Map<MarkupLayer, bool>? layerVisibility,
    SnapConfig? snapConfig,
    String? selectedAnnotationId,
    bool clearSelectedId = false,
    bool? isLayersPanelOpen,
    bool? isFullscreen,
    double? zoomLevel,
    List<Point2D>? activeStrokePoints,
    List<double>? activeStrokePressures,
    List<Point2D>? snapGuideLine,
    bool clearSnapGuide = false,
    bool? allowFingerDrawing,
    StylusConfig? stylusConfig,
    bool? isRightPanelOpen,
    int? rightPanelTab,
    bool? isPortraitToolDrawerOpen,
    bool? shapeFilled,
    double? shapeFillOpacity,
    bool? canUndo,
    bool? canRedo,
    bool? isAutosaving,
    bool? hasUnsavedChanges,
    String? lastSavedTimestamp,
    bool? isWipeLocked,
    bool? autoLockedDueToPalm,
    bool? isGloveMode,
    bool? isSearchOpen,
    DrawingTextToken? searchHighlightToken,
    bool clearSearchHighlight = false,
    String? currentUser,
    UserRole? userRole,
    Set<String>? visibleAuthorFilters,
    bool? isAdmin,
    bool? isApproved,
    List<AuditLogEntry>? auditLogs,
    String? jobPrefix,
    String? jobSuffix,
    String? activeFontFamily,
    String? activeTextAlignment,
    DrawingCalibration? calibration,
    bool clearCalibration = false,
    MeasurementUnit? activeMeasurementUnit,
    int? measurementPrecision,
    Point2D? pendingMeasureStart,
    bool clearPendingMeasureStart = false,
    Point2D? pendingCalibrationStart,
    bool clearPendingCalibrationStart = false,
    int? canvasQuarterTurns,
  }) {
    return MarkupEditorState(
      currentPage: currentPage ?? this.currentPage,
      annotations: annotations ?? this.annotations,
      selectedTool: selectedTool ?? this.selectedTool,
      selectedShape: selectedShape ?? this.selectedShape,
      activeQuickNoteType: activeQuickNoteType ?? this.activeQuickNoteType,
      activeStampType: activeStampType ?? this.activeStampType,
      activeColor: activeColor ?? this.activeColor,
      activeStrokeWidth: activeStrokeWidth ?? this.activeStrokeWidth,
      activeLabelSize: activeLabelSize ?? this.activeLabelSize,
      activeLayer: activeLayer ?? this.activeLayer,
      layerVisibility: layerVisibility ?? this.layerVisibility,
      snapConfig: snapConfig ?? this.snapConfig,
      selectedAnnotationId: clearSelectedId ? null : (selectedAnnotationId ?? this.selectedAnnotationId),
      isLayersPanelOpen: isLayersPanelOpen ?? this.isLayersPanelOpen,
      isFullscreen: isFullscreen ?? this.isFullscreen,
      zoomLevel: zoomLevel ?? this.zoomLevel,
      activeStrokePoints: activeStrokePoints ?? this.activeStrokePoints,
      activeStrokePressures: activeStrokePressures ?? this.activeStrokePressures,
      snapGuideLine: clearSnapGuide ? null : (snapGuideLine ?? this.snapGuideLine),
      allowFingerDrawing: allowFingerDrawing ?? this.allowFingerDrawing,
      stylusConfig: stylusConfig ?? this.stylusConfig,
      isRightPanelOpen: isRightPanelOpen ?? this.isRightPanelOpen,
      rightPanelTab: rightPanelTab ?? this.rightPanelTab,
      isPortraitToolDrawerOpen: isPortraitToolDrawerOpen ?? this.isPortraitToolDrawerOpen,
      shapeFilled: shapeFilled ?? this.shapeFilled,
      shapeFillOpacity: shapeFillOpacity ?? this.shapeFillOpacity,
      canUndo: canUndo ?? this.canUndo,
      canRedo: canRedo ?? this.canRedo,
      isAutosaving: isAutosaving ?? this.isAutosaving,
      hasUnsavedChanges: hasUnsavedChanges ?? this.hasUnsavedChanges,
      lastSavedTimestamp: lastSavedTimestamp ?? this.lastSavedTimestamp,
      isWipeLocked: isWipeLocked ?? this.isWipeLocked,
      autoLockedDueToPalm: autoLockedDueToPalm ?? this.autoLockedDueToPalm,
      isGloveMode: isGloveMode ?? this.isGloveMode,
      isSearchOpen: isSearchOpen ?? this.isSearchOpen,
      searchHighlightToken: clearSearchHighlight ? null : (searchHighlightToken ?? this.searchHighlightToken),
      currentUser: currentUser ?? this.currentUser,
      userRole: userRole ?? this.userRole,
      visibleAuthorFilters: visibleAuthorFilters ?? this.visibleAuthorFilters,
      isAdmin: isAdmin ?? this.isAdmin,
      isApproved: isApproved ?? this.isApproved,
      auditLogs: auditLogs ?? this.auditLogs,
      jobPrefix: jobPrefix ?? this.jobPrefix,
      jobSuffix: jobSuffix ?? this.jobSuffix,
      activeFontFamily: activeFontFamily ?? this.activeFontFamily,
      activeTextAlignment: activeTextAlignment ?? this.activeTextAlignment,
      calibration: clearCalibration ? null : (calibration ?? this.calibration),
      activeMeasurementUnit: activeMeasurementUnit ?? this.activeMeasurementUnit,
      measurementPrecision: measurementPrecision ?? this.measurementPrecision,
      pendingMeasureStart: clearPendingMeasureStart
          ? null
          : (pendingMeasureStart ?? this.pendingMeasureStart),
      pendingCalibrationStart: clearPendingCalibrationStart
          ? null
          : (pendingCalibrationStart ?? this.pendingCalibrationStart),
      canvasQuarterTurns: canvasQuarterTurns ?? this.canvasQuarterTurns,
    );
  }
}

class MarkupEditorController extends StateNotifier<MarkupEditorState> {
  final MarkupRepository _repository;
  final DrawingFile _drawing;
  final CalibrationRepository _calibrationRepository;
  final FieldSessionRepository _auditRepository;

  final List<List<AnnotationItem>> _undoStack = [];
  final List<List<AnnotationItem>> _redoStack = [];

  Timer? _autosaveDebounce;
  Timer? _holdToBeautifyTimer;

  MarkupEditorController(
    this._repository,
    this._drawing, {
    CalibrationRepository? calibrationRepository,
    FieldSessionRepository? auditRepository,
    String? initialUserName,
    UserRole? initialUserRole,
    MeasurementUnit? initialMeasurementUnit,
    bool? initialStylusOnly,
    bool? initialPressureEnabled,
  })  : _calibrationRepository = calibrationRepository ?? SqliteCalibrationRepository(),
        _auditRepository = auditRepository ?? SqliteFieldSessionRepository(),
        super(
          MarkupEditorState(
            isApproved: _drawing.isApproved,
            currentUser: initialUserName ?? 'Field Engineer',
            userRole: initialUserRole ?? UserRole.fieldEngineer,
            isAdmin: initialUserRole == UserRole.adminPe,
            activeMeasurementUnit: initialMeasurementUnit ?? MeasurementUnit.mm,
            allowFingerDrawing: !(initialStylusOnly ?? false),
            stylusConfig: StylusConfig(
              pressureSensitivityEnabled: initialPressureEnabled ?? true,
            ),
          ),
        ) {
    _loadPageMarkup(1);
    _loadAuditLogs();
  }

  Future<void> _loadAuditLogs() async {
    final logs = await _auditRepository.getAuditLogs(_drawing.id);
    if (!mounted) return;
    state = state.copyWith(auditLogs: logs);
  }

  Future<void> _recordAudit(String action, String details) async {
    final entry = AuditLogEntry(
      id: 'aud-${DateTime.now().microsecondsSinceEpoch}',
      drawingId: _drawing.id,
      action: action,
      author: state.currentUser,
      details: details,
      timestamp: DateTime.now(),
    );
    await _auditRepository.appendAuditLog(entry);
    if (!mounted) return;
    state = state.copyWith(auditLogs: [entry, ...state.auditLogs]);
  }

  Future<void> _loadPageMarkup(int page) async {
    final pageMarkup = await _repository.getPageMarkup(_drawing.id, page);
    if (!mounted) return;
    _undoStack.clear();
    _redoStack.clear();

    state = state.copyWith(
      currentPage: page,
      annotations: pageMarkup.annotations,
      clearCalibration: true,
      clearPendingMeasureStart: true,
      clearPendingCalibrationStart: true,
      canUndo: false,
      canRedo: false,
      hasUnsavedChanges: false,
      clearSelectedId: true,
      clearSnapGuide: true,
      isApproved: _drawing.isApproved,
    );

    final calibration = await _calibrationRepository.getCalibration(_drawing.id, page);
    if (!mounted || state.currentPage != page) return;
    if (calibration != null) {
      state = state.copyWith(calibration: calibration);
    }
  }

  void _pushUndoSnapshot() {
    _undoStack.add(List.from(state.annotations));
    _redoStack.clear();
    state = state.copyWith(canUndo: true, canRedo: false, hasUnsavedChanges: true);
    _triggerAutosave();
  }

  // --- Phase D: Multi-User & Author Layers ---

  void toggleAuthorFilter(String author) {
    final currentFilters = Set<String>.from(state.visibleAuthorFilters);
    if (currentFilters.isEmpty) {
      // If currently all authors visible, switch to all except this one
      final all = Set<String>.from(state.availableAuthors);
      all.remove(author);
      state = state.copyWith(visibleAuthorFilters: all);
    } else if (currentFilters.contains(author)) {
      currentFilters.remove(author);
      state = state.copyWith(visibleAuthorFilters: currentFilters);
    } else {
      currentFilters.add(author);
      state = state.copyWith(visibleAuthorFilters: currentFilters);
    }
  }

  void setAllAuthorsVisible() {
    state = state.copyWith(visibleAuthorFilters: const {});
  }

  void setOnlyCurrentUserVisible() {
    state = state.copyWith(visibleAuthorFilters: {state.currentUser});
  }

  void setCurrentUser(String userName) {
    state = state.copyWith(currentUser: userName);
  }

  // --- Phase D: Admin & Read-Only Locking ---

  void setAdminMode(bool enabled) {
    state = state.copyWith(
      isAdmin: enabled,
      userRole: enabled ? UserRole.adminPe : UserRole.fieldEngineer,
    );
  }

  void setUserRole(UserRole role) {
    state = state.copyWith(
      userRole: role,
      isAdmin: role == UserRole.adminPe,
    );
    _recordAudit('ROLE_CHANGED', 'Active role set to ${role.displayName}');
  }

  bool canApplyStamp(String? sealCode) {
    if (!UserRole.isControlledSeal(sealCode)) return true;
    return state.userRole.canApplyControlledSeals || state.isAdmin;
  }

  void reopenDrawing() {
    state = state.copyWith(isApproved: false, isAdmin: true, userRole: UserRole.adminPe);
    _recordAudit('DRAWING_REOPENED', 'Unlocked approved drawing for revision');
    _triggerAutosave();
  }

  // --- Phase D: Photo & GPS Pinning ---

  void addPhotoPin({
    required double x,
    required double y,
    required String base64Image,
    GpsCoord? gps,
    required String caption,
    String accuracy = '±2.8m',
    String? locationDescription,
    String? linkedIssueRef,
  }) {
    if (state.isWipeLocked || state.isReadOnly) return;
    _pushUndoSnapshot();

    final newAnnotation = AnnotationItem(
      id: 'photo-${DateTime.now().microsecondsSinceEpoch}',
      type: AnnotationType.photoPin,
      layer: MarkupLayer.photos,
      color: const Color(0xFF185FA5),
      strokeWidth: 2.0,
      points: [Point2D(x, y)],
      photoIds: [base64Image],
      gps: gps,
      text: caption,
      author: state.currentUser,
      metadata: {
        'accuracy': accuracy,
        'caption': caption,
        if (locationDescription != null && locationDescription.isNotEmpty)
          'locationDescription': locationDescription,
        if (linkedIssueRef != null && linkedIssueRef.isNotEmpty)
          'linkedIssueRef': linkedIssueRef,
        'timestamp': DateTime.now().toIso8601String(),
      },
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final updated = List<AnnotationItem>.from(state.annotations)..add(newAnnotation);
    state = state.copyWith(
      annotations: updated,
      selectedAnnotationId: newAnnotation.id,
    );
    HapticFeedback.selectionClick();
  }

  void updateAnnotationCaption(String annotationId, String newCaption) {
    if (state.isWipeLocked || state.isReadOnly) return;
    final idx = state.annotations.indexWhere((a) => a.id == annotationId);
    if (idx == -1) return;
    final item = state.annotations[idx];
    if (!state.isAdmin && item.author != null && item.author != state.currentUser) return;
    _pushUndoSnapshot();
    final updatedMeta = Map<String, dynamic>.from(item.metadata ?? {});
    updatedMeta['caption'] = newCaption;
    final updated = List<AnnotationItem>.from(state.annotations);
    updated[idx] = item.copyWith(
      text: newCaption,
      metadata: updatedMeta,
      updatedAt: DateTime.now(),
    );
    state = state.copyWith(annotations: updated);
  }

  // --- Phase 2: Drawing Calibration, Measurements & Numbered Callouts ---

  void setMeasurementUnit(MeasurementUnit unit) {
    state = state.copyWith(activeMeasurementUnit: unit);
  }

  void setMeasurementPrecision(int precision) {
    state = state.copyWith(measurementPrecision: precision.clamp(0, 3));
  }

  void setPendingCalibrationStart(Point2D? point) {
    state = state.copyWith(
      pendingCalibrationStart: point,
      clearPendingCalibrationStart: point == null,
    );
  }

  void setPendingMeasureStart(Point2D? point) {
    state = state.copyWith(
      pendingMeasureStart: point,
      clearPendingMeasureStart: point == null,
    );
  }

  Future<void> applyCalibration({
    required Point2D pointA,
    required Point2D pointB,
    required double realDistanceMm,
    double aspectRatio = 1.414,
  }) async {
    final cal = DrawingCalibration(
      drawingId: _drawing.id,
      pageNumber: state.currentPage,
      pointA: pointA,
      pointB: pointB,
      realDistanceMm: realDistanceMm,
      aspectRatio: aspectRatio,
      isRasterWarning: !_drawing.isPdf,
      calibratedAt: DateTime.now(),
      calibratedBy: state.currentUser,
    );
    if (!cal.isValid) return;
    await _calibrationRepository.saveCalibration(cal);
    if (!mounted) return;
    state = state.copyWith(
      calibration: cal,
      clearPendingCalibrationStart: true,
      selectedTool: MarkupTool.measure,
    );
    _recordAudit('CALIBRATION_APPLIED', 'Sheet ${cal.pageNumber} calibrated (${cal.realDistanceMm.toStringAsFixed(1)} mm ref)');
    HapticFeedback.lightImpact();
  }

  Future<void> clearCalibration() async {
    await _calibrationRepository.deleteCalibration(_drawing.id, state.currentPage);
    if (!mounted) return;
    state = state.copyWith(
      clearCalibration: true,
      clearPendingCalibrationStart: true,
    );
  }

  AnnotationItem? addDimensionMeasurement({
    required Point2D p1,
    required Point2D p2,
  }) {
    if (state.isWipeLocked || state.isReadOnly) return null;
    final cal = state.calibration;
    final isCalibrated = cal != null && cal.isValid;
    final distMm = isCalibrated ? cal.measureDistanceMm(p1, p2) : null;
    final labelText = isCalibrated
        ? '~${state.activeMeasurementUnit.formatFromMm(distMm!, precision: state.measurementPrecision)}'
        : 'UNCALIBRATED';

    _pushUndoSnapshot();
    final ann = AnnotationItem(
      id: 'dim-${DateTime.now().microsecondsSinceEpoch}',
      type: AnnotationType.dimension,
      layer: MarkupLayer.measurements,
      color: const Color(0xFF1F6B2D),
      strokeWidth: 2.0,
      points: [p1, p2],
      text: labelText,
      value: distMm,
      unit: 'mm',
      author: state.currentUser,
      changeType: 'dimension',
      metadata: {
        'calibrated': isCalibrated,
        'displayUnit': state.activeMeasurementUnit.name,
        if (!isCalibrated) 'warning': 'Uncalibrated pixel-based measurement',
        if (_drawing.fileType.toUpperCase() != 'PDF') 'rasterWarning': true,
      },
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    state = state.copyWith(
      annotations: [...state.annotations, ann],
      clearPendingMeasureStart: true,
      selectedAnnotationId: ann.id,
    );
    HapticFeedback.selectionClick();
    return ann;
  }

  AnnotationItem? addNumberedCallout({
    required Point2D target,
    String note = '',
  }) {
    if (state.isWipeLocked || state.isReadOnly) return null;
    final refCode = state.nextCalloutRef;
    final boxOrigin = Point2D(
      (target.x + 0.06).clamp(0.02, 0.86),
      (target.y - 0.05).clamp(0.02, 0.90),
    );
    final displayText = note.trim().isEmpty ? refCode : '$refCode ${note.trim()}';

    _pushUndoSnapshot();
    final ann = AnnotationItem(
      id: 'cal-${DateTime.now().microsecondsSinceEpoch}',
      type: AnnotationType.callout,
      layer: MarkupLayer.issues,
      color: state.activeColor,
      strokeWidth: 2.0,
      points: [target, boxOrigin],
      text: displayText,
      author: state.currentUser,
      changeType: 'issue',
      metadata: {
        'calloutRef': refCode,
        'fontFamily': state.activeFontFamily,
      },
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    state = state.copyWith(
      annotations: [...state.annotations, ann],
      selectedAnnotationId: ann.id,
    );
    HapticFeedback.selectionClick();
    return ann;
  }

  // --- Phase C: Text Search & Tap-To-Attach ---

  void toggleSearch([bool? force]) {
    final next = force ?? !state.isSearchOpen;
    state = state.copyWith(
      isSearchOpen: next,
      clearSearchHighlight: !next,
    );
  }

  void setSearchHighlight(DrawingTextToken? token) {
    state = state.copyWith(
      searchHighlightToken: token,
      clearSearchHighlight: token == null,
    );
  }

  AttachedTag? findAttachedTagAt(Point2D tapPoint, Size canvasSize, {double thresholdPixels = 24.0}) {
    final tokensOnPage = _drawing.extractedTokens.where((t) => t.pageNumber == state.currentPage);
    DrawingTextToken? bestToken;
    double minDistance = thresholdPixels + 0.001;

    for (final token in tokensOnPage) {
      final tokenCenterX = (token.x + token.width / 2) * canvasSize.width;
      final tokenCenterY = (token.y + token.height / 2) * canvasSize.height;

      final tapX = tapPoint.x * canvasSize.width;
      final tapY = tapPoint.y * canvasSize.height;

      final dx = (tokenCenterX - tapX).abs();
      final dy = (tokenCenterY - tapY).abs();
      final dist = math.sqrt(dx * dx + dy * dy);

      if (dist <= thresholdPixels && dist < minDistance) {
        minDistance = dist;
        bestToken = token;
      }
    }

    if (bestToken != null) {
      return AttachedTag(
        text: bestToken.text,
        bbox: [bestToken.x, bestToken.y, bestToken.width, bestToken.height],
      );
    }
    return null;
  }

  // --- Wipe Lock ---

  void toggleWipeLock([bool? forceState]) {
    final newState = forceState ?? !state.isWipeLocked;
    state = state.copyWith(
      isWipeLocked: newState,
      autoLockedDueToPalm: false,
      activeStrokePoints: const [],
      clearSnapGuide: true,
    );
    HapticFeedback.mediumImpact();
  }

  void triggerPalmClothAutoLock() {
    if (state.isWipeLocked) return;
    state = state.copyWith(
      isWipeLocked: true,
      autoLockedDueToPalm: true,
      activeStrokePoints: const [],
      clearSnapGuide: true,
    );
    HapticFeedback.heavyImpact();
  }

  void unlockWipe() {
    state = state.copyWith(
      isWipeLocked: false,
      autoLockedDueToPalm: false,
    );
    HapticFeedback.lightImpact();
  }

  void setGloveMode(bool enabled) {
    state = state.copyWith(
      isGloveMode: enabled,
      activeStrokeWidth: enabled && state.activeStrokeWidth < 4.0 ? 4.0 : state.activeStrokeWidth,
    );
  }

  // --- Offline Conflict Resolution & Restore ---

  void resolveOfflineSyncConflicts(List<AnnotationItem> remoteAnnotations) {
    final resolved = AnnotationConflictResolver.resolveConflicts(
      localAnnotations: state.annotations,
      remoteAnnotations: remoteAnnotations,
    );
    _pushUndoSnapshot();
    state = state.copyWith(annotations: resolved);
    _triggerAutosave();
  }

  void restoreConflictCopy(String conflictCopyId) {
    _pushUndoSnapshot();
    final updated = AnnotationConflictResolver.restoreConflictCopy(
      annotations: state.annotations,
      conflictCopyId: conflictCopyId,
    );
    state = state.copyWith(annotations: updated);
    _triggerAutosave();
  }

  // --- Phase B/C: Quick-Notes & Tap-to-Attach ---

  void setQuickNoteType(QuickNoteType qType, bool isOutdoor) {
    state = state.copyWith(
      selectedTool: MarkupTool.quickNote,
      activeQuickNoteType: qType,
      activeColor: qType.getColor(isOutdoor),
      clearSelectedId: true,
    );
  }

  void setStampType(StampType stampType, bool isOutdoor) {
    state = state.copyWith(
      selectedTool: MarkupTool.stamp,
      activeStampType: stampType,
      activeColor: stampType.getColor(isOutdoor),
      clearSelectedId: true,
    );
  }

  void addQuickNote({
    required String text,
    required String changeType,
    required Color color,
    required double x,
    required double y,
    AttachedTag? attachedTag,
  }) {
    if (state.isWipeLocked || state.isReadOnly) return;
    _pushUndoSnapshot();

    final newAnnotation = AnnotationItem(
      id: 'qn-${DateTime.now().microsecondsSinceEpoch}',
      type: AnnotationType.text,
      layer: MarkupLayer.markups,
      color: color,
      strokeWidth: 1.5,
      points: [Point2D(x, y)],
      text: text,
      changeType: changeType,
      attachedTag: attachedTag,
      author: state.currentUser,
      size: 'M',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final updated = List<AnnotationItem>.from(state.annotations)..add(newAnnotation);
    state = state.copyWith(
      annotations: updated,
      selectedAnnotationId: newAnnotation.id,
    );
    HapticFeedback.selectionClick();
  }

  void addNoteBox({
    required String text,
    required double x,
    required double y,
    Color? color,
  }) {
    if (state.isWipeLocked || state.isReadOnly) return;
    _pushUndoSnapshot();

    final noteColor = color ?? state.activeColor;
    final newAnnotation = AnnotationItem(
      id: 'note-${DateTime.now().microsecondsSinceEpoch}',
      type: AnnotationType.noteBox,
      layer: MarkupLayer.markups,
      color: noteColor,
      strokeWidth: 1.5,
      points: [Point2D(x, y)],
      text: text,
      changeType: 'note',
      author: state.currentUser,
      size: 'M',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final updated = List<AnnotationItem>.from(state.annotations)..add(newAnnotation);
    state = state.copyWith(
      annotations: updated,
      selectedAnnotationId: newAnnotation.id,
    );
    HapticFeedback.selectionClick();
  }

  bool addStamp({
    required String stampTitle,
    required Color color,
    required double x,
    required double y,
    String? sealCode,
    String? userName,
    bool isLocked = true,
  }) {
    if (state.isWipeLocked || state.isReadOnly) return false;
    if (!canApplyStamp(sealCode)) {
      _recordAudit('SEAL_BLOCKED', 'Blocked controlled seal "$sealCode" for role ${state.userRole.displayName}');
      return false;
    }
    _pushUndoSnapshot();

    final authorName = userName ?? state.currentUser;
    final nowStr = DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now());
    final newAnnotation = AnnotationItem(
      id: 'stamp-${DateTime.now().microsecondsSinceEpoch}',
      type: AnnotationType.stamp,
      layer: MarkupLayer.inspection,
      color: color,
      strokeWidth: 2.0,
      points: [Point2D(x, y)],
      text: sealCode == 'jobNumber' ? state.fullJobNumber : stampTitle,
      changeType: 'stamp',
      author: authorName,
      metadata: {
        'date': nowStr,
        'user': authorName,
        'sealType': sealCode,
        'isLocked': isLocked,
      },
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final updated = List<AnnotationItem>.from(state.annotations)..add(newAnnotation);
    state = state.copyWith(
      annotations: updated,
      selectedAnnotationId: newAnnotation.id,
    );
    _recordAudit('STAMP_ADDED', '$stampTitle (${sealCode ?? "status"})');
    HapticFeedback.heavyImpact();
    return true;
  }

  /// Places all 3 standard seals and the signature in predefined engineering title block slots
  bool applyStandardTitleBlockSealSet() {
    if (state.isWipeLocked || state.isReadOnly) return false;
    if (!canApplyStamp('peSeal')) {
      _recordAudit('SEAL_BLOCKED', 'Blocked standard seal set for role ${state.userRole.displayName}');
      return false;
    }
    _pushUndoSnapshot();

    final authorName = state.currentUser;
    final nowStr = DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now());
    final ts = DateTime.now().microsecondsSinceEpoch;

    // Standard A3 Title Block coordinates:
    // Seals 1, 2, 3 aligned in standard approval row
    // Official Signature and Job Number badge positioned right underneath
    final standardSet = <AnnotationItem>[
      // Seal 1: QA/QC Approved
      AnnotationItem(
        id: 'seal-qa-$ts',
        type: AnnotationType.stamp,
        layer: MarkupLayer.inspection,
        color: const Color(0xFF1B5E20),
        strokeWidth: 2.0,
        points: const [Point2D(0.68, 0.79)],
        text: 'QA / QC APPROVED (Seal 1)',
        changeType: 'stamp',
        author: authorName,
        metadata: {'date': nowStr, 'user': authorName, 'sealType': 'qaQcSeal', 'isLocked': false},
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
      // Seal 2: Safety & Structural Integrity
      AnnotationItem(
        id: 'seal-safety-$ts',
        type: AnnotationType.stamp,
        layer: MarkupLayer.inspection,
        color: const Color(0xFF0D47A1),
        strokeWidth: 2.0,
        points: const [Point2D(0.79, 0.79)],
        text: 'SAFETY & STRUCTURAL (Seal 2)',
        changeType: 'stamp',
        author: authorName,
        metadata: {'date': nowStr, 'user': authorName, 'sealType': 'safetySeal', 'isLocked': false},
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
      // Seal 3: Licensed PE Seal
      AnnotationItem(
        id: 'seal-pe-$ts',
        type: AnnotationType.stamp,
        layer: MarkupLayer.inspection,
        color: const Color(0xFFB71C1C),
        strokeWidth: 2.0,
        points: const [Point2D(0.89, 0.79)],
        text: 'LICENSED PE SEAL (Seal 3)',
        changeType: 'stamp',
        author: authorName,
        metadata: {'date': nowStr, 'user': authorName, 'sealType': 'peSeal', 'isLocked': false},
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
      // Reusable Signature
      AnnotationItem(
        id: 'seal-sig-$ts',
        type: AnnotationType.stamp,
        layer: MarkupLayer.inspection,
        color: const Color(0xFF1A237E),
        strokeWidth: 2.0,
        points: const [Point2D(0.71, 0.90)],
        text: 'OFFICIAL SIGNATURE',
        changeType: 'stamp',
        author: authorName,
        metadata: {'date': nowStr, 'user': authorName, 'sealType': 'signature', 'isLocked': false},
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
      // Job Number Badge
      AnnotationItem(
        id: 'seal-job-$ts',
        type: AnnotationType.stamp,
        layer: MarkupLayer.inspection,
        color: const Color(0xFF37474F),
        strokeWidth: 2.0,
        points: const [Point2D(0.86, 0.90)],
        text: state.fullJobNumber,
        changeType: 'stamp',
        author: authorName,
        metadata: {'date': nowStr, 'user': authorName, 'sealType': 'jobNumber', 'isLocked': false},
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    ];

    final updated = List<AnnotationItem>.from(state.annotations)..addAll(standardSet);
    state = state.copyWith(annotations: updated);
    HapticFeedback.heavyImpact();
    _recordAudit('SEAL_SET_APPLIED', 'Applied standard title-block seal set');
    return true;
  }

  /// Updates dynamic 3-digit suffix of the job number and synchronizes drawing badges
  void setJobSuffix(String suffix) {
    final clean = suffix.trim();
    final updatedJobNumber = '${state.jobPrefix}$clean';

    final updatedAnnotations = state.annotations.map((a) {
      if (a.type == AnnotationType.stamp && a.metadata?['sealType'] == 'jobNumber') {
        return a.copyWith(text: updatedJobNumber, updatedAt: DateTime.now());
      }
      return a;
    }).toList();

    state = state.copyWith(
      jobSuffix: clean,
      annotations: updatedAnnotations,
    );
  }

  /// Toggles Palm Rejection / Stylus-Only mode
  void toggleStylusOnly() {
    state = state.copyWith(allowFingerDrawing: !state.allowFingerDrawing);
  }

  void setAllowFingerDrawing(bool allow) {
    state = state.copyWith(allowFingerDrawing: allow);
  }

  // --- Phase 1: Active Stylus, Panel & Shape Preferences ---

  void setStylusConfig(StylusConfig config) {
    state = state.copyWith(stylusConfig: config);
  }

  void togglePressureSensitivity() {
    state = state.copyWith(
      stylusConfig: state.stylusConfig.copyWith(
        pressureSensitivityEnabled: !state.stylusConfig.pressureSensitivityEnabled,
      ),
    );
  }

  void setPressureCurve(PressureCurve curve) {
    state = state.copyWith(
      stylusConfig: state.stylusConfig.copyWith(pressureCurve: curve),
    );
  }

  void toggleStylusButtonAsEraser() {
    state = state.copyWith(
      stylusConfig: state.stylusConfig.copyWith(
        stylusButtonAsEraser: !state.stylusConfig.stylusButtonAsEraser,
      ),
    );
  }

  void recordStylusSample({required double? normalizedPressure}) {
    final variable = StylusConfig.isVariablePressureSample(normalizedPressure);
    final current = state.stylusConfig;
    if (current.stylusHardwareDetected &&
        (current.variablePressureDetected || !variable) &&
        (normalizedPressure == null ||
            (current.lastRawPressure - normalizedPressure).abs() < 0.05)) {
      return;
    }
    state = state.copyWith(
      stylusConfig: current.copyWith(
        stylusHardwareDetected: true,
        variablePressureDetected: current.variablePressureDetected || variable,
        lastRawPressure: normalizedPressure ?? current.lastRawPressure,
      ),
    );
  }

  void toggleRightPanel() {
    state = state.copyWith(isRightPanelOpen: !state.isRightPanelOpen);
  }

  void setRightPanelTab(int tabIndex) {
    state = state.copyWith(
      rightPanelTab: tabIndex.clamp(0, 2),
      isRightPanelOpen: true,
    );
  }

  void togglePortraitToolDrawer() {
    state = state.copyWith(isPortraitToolDrawerOpen: !state.isPortraitToolDrawerOpen);
  }

  void setPortraitToolDrawerOpen(bool open) {
    state = state.copyWith(isPortraitToolDrawerOpen: open);
  }

  void toggleShapeFilled() {
    state = state.copyWith(shapeFilled: !state.shapeFilled);
  }

  void setShapeFillOpacity(double opacity) {
    state = state.copyWith(shapeFillOpacity: opacity.clamp(0.05, 0.6));
  }

  void rotateCanvasClockwise() {
    state = state.copyWith(canvasQuarterTurns: (state.canvasQuarterTurns + 1) % 4);
  }

  void resetCanvasRotation() {
    state = state.copyWith(canvasQuarterTurns: 0);
  }

  void updateSelectedAnnotationStrokeWidth(double width) {
    final clamped = state.isGloveMode && width < 4.0 ? 4.0 : width;
    state = state.copyWith(activeStrokeWidth: clamped);
    if (state.selectedAnnotationId == null) return;
    final index = state.annotations.indexWhere((a) => a.id == state.selectedAnnotationId);
    if (index == -1) return;
    final item = state.annotations[index];
    if (item.type == AnnotationType.stamp || item.metadata?['isLocked'] == true) return;
    if (!state.isAdmin && item.author != null && item.author != state.currentUser) return;

    _pushUndoSnapshot();
    final updated = List<AnnotationItem>.from(state.annotations);
    updated[index] = item.copyWith(strokeWidth: clamped, updatedAt: DateTime.now());
    state = state.copyWith(annotations: updated);
  }

  void updateSelectedAnnotationLayer(MarkupLayer layer) {
    if (state.selectedAnnotationId == null) return;
    final index = state.annotations.indexWhere((a) => a.id == state.selectedAnnotationId);
    if (index == -1) return;
    final item = state.annotations[index];
    if (item.metadata?['isLocked'] == true) return;
    if (!state.isAdmin && item.author != null && item.author != state.currentUser) return;

    _pushUndoSnapshot();
    final updated = List<AnnotationItem>.from(state.annotations);
    updated[index] = item.copyWith(layer: layer, updatedAt: DateTime.now());
    state = state.copyWith(annotations: updated);
  }

  // --- Tool & Property Selection ---

  void selectTool(MarkupTool tool) {
    state = state.copyWith(
      selectedTool: tool,
      clearSelectedId: true,
    );
  }

  void selectShape(AnnotationType shape) {
    state = state.copyWith(
      selectedTool: MarkupTool.shapes,
      selectedShape: shape,
    );
  }

  void setColor(Color color) {
    state = state.copyWith(activeColor: color);
    if (state.selectedAnnotationId != null) {
      final index = state.annotations.indexWhere((a) => a.id == state.selectedAnnotationId);
      if (index != -1) {
        final item = state.annotations[index];
        if (item.type == AnnotationType.stamp || item.metadata?['isLocked'] == true) return;
        if (!state.isAdmin && item.author != null && item.author != state.currentUser) return;

        _pushUndoSnapshot();
        final updated = List<AnnotationItem>.from(state.annotations);
        updated[index] = item.copyWith(color: color, updatedAt: DateTime.now());
        state = state.copyWith(annotations: updated);
      }
    }
  }

  void setStrokeWidth(double width) {
    final effectiveWidth = state.isGloveMode && width < 4.0 ? 4.0 : width;
    state = state.copyWith(activeStrokeWidth: effectiveWidth);
  }

  void setLabelSize(String size) {
    state = state.copyWith(activeLabelSize: size);
  }

  void setActiveLayer(MarkupLayer layer) {
    state = state.copyWith(activeLayer: layer);
  }

  void toggleLayer(MarkupLayer layer) {
    final current = state.layerVisibility[layer] ?? true;
    final updated = Map<MarkupLayer, bool>.from(state.layerVisibility)..[layer] = !current;
    state = state.copyWith(layerVisibility: updated);
  }

  void setSnapConfig(SnapConfig config) {
    state = state.copyWith(snapConfig: config);
  }

  void toggleLayersPanel() {
    state = state.copyWith(isLayersPanelOpen: !state.isLayersPanelOpen);
  }

  void toggleFullscreen() {
    state = state.copyWith(isFullscreen: !state.isFullscreen);
  }

  void setZoomLevel(double zoom) {
    state = state.copyWith(zoomLevel: zoom);
  }

  void selectAnnotation(String? id) {
    state = state.copyWith(
      selectedAnnotationId: id,
      clearSelectedId: id == null,
    );
  }

  // --- Realtime Vector Inking & Beautification ---

  void startStroke(Point2D point, {double? pressure}) {
    if (state.isWipeLocked || state.isReadOnly) return;
    _holdToBeautifyTimer?.cancel();
    final pressures = pressure != null ? <double>[pressure.clamp(0.0, 1.0)] : const <double>[];
    state = state.copyWith(
      activeStrokePoints: [point],
      activeStrokePressures: pressures,
      clearSelectedId: true,
      clearSnapGuide: true,
    );
  }

  void appendStrokePoint(Point2D point, {double? pressure}) {
    if (state.isWipeLocked || state.isReadOnly || state.activeStrokePoints.isEmpty) return;

    final updated = List<Point2D>.from(state.activeStrokePoints)..add(point);
    final updatedPressures = pressure != null && state.activeStrokePressures.isNotEmpty
        ? (List<double>.from(state.activeStrokePressures)..add(pressure.clamp(0.0, 1.0)))
        : state.activeStrokePressures;
    state = state.copyWith(
      activeStrokePoints: updated,
      activeStrokePressures: updatedPressures,
    );

    if (state.snapConfig.isEnabled && updated.length >= 4) {
      final start = updated.first;
      final current = updated.last;
      final snapped = StrokeBeautifier.snapAngle(
        origin: start,
        target: current,
        axisSet: state.snapConfig.axisSet,
        toleranceDegrees: state.snapConfig.angleToleranceDegrees,
      );
      state = state.copyWith(snapGuideLine: [start, snapped]);
    }
  }

  void cancelStroke() {
    _holdToBeautifyTimer?.cancel();
    if (state.activeStrokePoints.isNotEmpty || state.activeStrokePressures.isNotEmpty) {
      state = state.copyWith(
        activeStrokePoints: const [],
        activeStrokePressures: const [],
        clearSnapGuide: true,
      );
    }
  }

  /// Linearly resamples captured pressures to match beautified stroke points.
  List<double>? _resamplePressures(List<double> raw, int targetCount) {
    if (raw.length < 2 || targetCount < 2) return null;
    if (raw.length == targetCount) return List<double>.from(raw);
    return List<double>.generate(targetCount, (i) {
      final pos = (i / (targetCount - 1)) * (raw.length - 1);
      final lo = pos.floor();
      final hi = math.min(lo + 1, raw.length - 1);
      final frac = pos - lo;
      return raw[lo] + (raw[hi] - raw[lo]) * frac;
    });
  }

  void finishStroke() {
    if (state.isWipeLocked || state.isReadOnly) return;
    _holdToBeautifyTimer?.cancel();
    if (state.activeStrokePoints.isEmpty) return;

    _pushUndoSnapshot();

    AnnotationType? forcedType;
    if (state.selectedTool == MarkupTool.marker) forcedType = AnnotationType.marker;
    if (state.selectedTool == MarkupTool.highlighter) forcedType = AnnotationType.highlighter;
    if (state.selectedTool == MarkupTool.shapes) forcedType = state.selectedShape;
    if (state.selectedTool == MarkupTool.strikeOut) forcedType = AnnotationType.strikeOut;

    final beautified = StrokeBeautifier.beautify(
      rawPoints: state.activeStrokePoints,
      color: state.activeColor,
      strokeWidth: state.activeStrokeWidth,
      snapConfig: state.snapConfig,
      layer: state.activeLayer,
      forcedType: forcedType,
    );

    if (beautified.didSnap) {
      HapticFeedback.lightImpact();
    }

    final isFreehandInk = beautified.type == AnnotationType.stroke ||
        beautified.type == AnnotationType.marker;
    final usePressure = isFreehandInk &&
        state.stylusConfig.pressureSensitivityEnabled &&
        state.stylusConfig.variablePressureDetected &&
        state.activeStrokePressures.length >= 2;
    final curve = state.stylusConfig.pressureCurve;
    final curvedPressures = usePressure
        ? _resamplePressures(
            state.activeStrokePressures.map((p) => curve.apply(p)).toList(),
            beautified.points.length,
          )
        : null;

    final isFillableShape = beautified.type == AnnotationType.rectangle ||
        beautified.type == AnnotationType.circle ||
        beautified.type == AnnotationType.cloud;
    Map<String, dynamic>? mergedMetadata = beautified.metadata != null
        ? Map<String, dynamic>.from(beautified.metadata!)
        : null;
    if (isFillableShape && state.shapeFilled) {
      mergedMetadata ??= <String, dynamic>{};
      mergedMetadata['filled'] = true;
      mergedMetadata['fillOpacity'] = state.shapeFillOpacity;
    }

    final newAnnotation = AnnotationItem(
      id: 'ann-${DateTime.now().microsecondsSinceEpoch}',
      type: beautified.type,
      layer: state.activeLayer,
      color: state.activeColor,
      strokeWidth: state.activeStrokeWidth,
      points: beautified.points,
      rawPoints: beautified.didSnap ? state.activeStrokePoints : null,
      pointPressures: curvedPressures,
      metadata: mergedMetadata,
      changeType: state.selectedTool == MarkupTool.strikeOut ? 'delete' : null,
      text: state.selectedTool == MarkupTool.strikeOut ? 'DELETE' : null,
      author: state.currentUser,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final updatedAnnotations = List<AnnotationItem>.from(state.annotations)..add(newAnnotation);

    state = state.copyWith(
      annotations: updatedAnnotations,
      activeStrokePoints: const [],
      activeStrokePressures: const [],
      clearSnapGuide: true,
    );
  }

  // --- Whole Item Eraser (Protected for Multi-User) ---

  bool eraseAt(Point2D hitPoint) {
    if (state.isWipeLocked || state.isReadOnly) return false;
    int hitIndex = -1;

    for (int i = state.annotations.length - 1; i >= 0; i--) {
      final ann = state.annotations[i];
      if (ann.isConflictCopy) continue;
      if (ann.type == AnnotationType.stamp || ann.metadata?['isLocked'] == true) continue;
      if (state.layerVisibility[ann.layer] == false) continue;
      if (!state.isAuthorVisible(ann.author)) continue;

      // Multi-User Protection: Can only erase annotations created by current user unless Admin
      if (!state.isAdmin && ann.author != null && ann.author != state.currentUser) continue;

      if (_isAnnotationHit(ann, hitPoint)) {
        hitIndex = i;
        break;
      }
    }

    if (hitIndex != -1) {
      _pushUndoSnapshot();
      final updated = List<AnnotationItem>.from(state.annotations)..removeAt(hitIndex);
      state = state.copyWith(
        annotations: updated,
        clearSelectedId: true,
      );
      HapticFeedback.selectionClick();
      return true;
    }
    return false;
  }

  bool _isAnnotationHit(AnnotationItem ann, Point2D p) {
    if (ann.points.isEmpty) return false;

    if (ann.type == AnnotationType.text || ann.type == AnnotationType.callout || ann.type == AnnotationType.noteBox || ann.type == AnnotationType.stamp || ann.type == AnnotationType.photoPin) {
      final origin = ann.points.first;
      return (p.x >= origin.x - 0.04 && p.x <= origin.x + 0.22 &&
              p.y >= origin.y - 0.04 && p.y <= origin.y + 0.12);
    }

    for (int i = 0; i < ann.points.length; i++) {
      if ((p.x - ann.points[i].x).abs() < 0.025 && (p.y - ann.points[i].y).abs() < 0.025) {
        return true;
      }
    }

    for (int i = 0; i < ann.points.length - 1; i++) {
      final p1 = ann.points[i];
      final p2 = ann.points[i + 1];
      final dx = p2.x - p1.x;
      final dy = p2.y - p1.y;
      final lenSq = dx * dx + dy * dy;
      if (lenSq == 0) continue;

      final t = (((p.x - p1.x) * dx + (p.y - p1.y) * dy) / lenSq).clamp(0.0, 1.0);
      final projX = p1.x + t * dx;
      final projY = p1.y + t * dy;
      final dist = (p.x - projX) * (p.x - projX) + (p.y - projY) * (p.y - projY);

      if (dist < 0.0006) return true;
    }

    return false;
  }

  // --- Text Labels ---

  void addLabel({
    required String text,
    required double x,
    required double y,
    String size = 'M',
    Color? color,
    String? fontFamily,
    String? alignment,
  }) {
    if (state.isWipeLocked || state.isReadOnly) return;
    _pushUndoSnapshot();

    final chosenFont = fontFamily ?? state.activeFontFamily;
    final chosenAlignment = alignment ?? state.activeTextAlignment;

    final newAnnotation = AnnotationItem(
      id: 'lbl-${DateTime.now().microsecondsSinceEpoch}',
      type: AnnotationType.text,
      layer: state.activeLayer,
      color: color ?? state.activeColor,
      strokeWidth: 1.5,
      points: [Point2D(x, y)],
      text: text,
      author: state.currentUser,
      size: size,
      metadata: {
        'fontFamily': chosenFont,
        'alignment': chosenAlignment,
      },
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final updated = List<AnnotationItem>.from(state.annotations)..add(newAnnotation);
    state = state.copyWith(
      annotations: updated,
      selectedAnnotationId: newAnnotation.id,
    );
  }

  /// Sets the active downloaded font for handwriting & text annotations
  void setActiveFont(String fontId) {
    state = state.copyWith(activeFontFamily: fontId);

    // If an annotation is currently selected, update its font dynamically
    if (state.selectedAnnotationId != null) {
      final index = state.annotations.indexWhere((a) => a.id == state.selectedAnnotationId);
      if (index != -1 && (state.annotations[index].type == AnnotationType.text || state.annotations[index].type == AnnotationType.callout)) {
        final item = state.annotations[index];
        final updatedMeta = Map<String, dynamic>.from(item.metadata ?? {});
        updatedMeta['fontFamily'] = fontId;
        final updatedList = List<AnnotationItem>.from(state.annotations);
        updatedList[index] = item.copyWith(metadata: updatedMeta, updatedAt: DateTime.now());
        state = state.copyWith(annotations: updatedList);
      }
    }
  }

  /// Sets active text alignment ('left', 'center', 'right')
  void setTextAlignment(String alignment) {
    state = state.copyWith(activeTextAlignment: alignment);

    // If a text annotation is currently selected, update its alignment dynamically
    if (state.selectedAnnotationId != null) {
      final index = state.annotations.indexWhere((a) => a.id == state.selectedAnnotationId);
      if (index != -1 && state.annotations[index].type == AnnotationType.text) {
        final item = state.annotations[index];
        final updatedMeta = Map<String, dynamic>.from(item.metadata ?? {});
        updatedMeta['alignment'] = alignment;
        final updatedList = List<AnnotationItem>.from(state.annotations);
        updatedList[index] = item.copyWith(metadata: updatedMeta, updatedAt: DateTime.now());
        state = state.copyWith(annotations: updatedList);
      }
    }
  }

  /// Updates an existing label's text, size, color, font, or alignment
  void updateLabel({
    required String annotationId,
    required String text,
    String? size,
    Color? color,
    String? fontFamily,
    String? alignment,
  }) {
    if (state.isWipeLocked || state.isReadOnly) return;
    final index = state.annotations.indexWhere((a) => a.id == annotationId);
    if (index == -1) return;

    _pushUndoSnapshot();
    final item = state.annotations[index];
    final updatedMeta = Map<String, dynamic>.from(item.metadata ?? {});
    if (fontFamily != null) updatedMeta['fontFamily'] = fontFamily;
    if (alignment != null) updatedMeta['alignment'] = alignment;

    final updated = List<AnnotationItem>.from(state.annotations);
    updated[index] = item.copyWith(
      text: text,
      size: size ?? item.size,
      color: color ?? item.color,
      metadata: updatedMeta,
      updatedAt: DateTime.now(),
    );

    state = state.copyWith(
      annotations: updated,
      hasUnsavedChanges: true,
      canUndo: true,
    );
  }

  /// Converts a handwritten pen stroke into aligned text in the downloaded font
  void convertAnnotationToText({
    required String annotationId,
    required String text,
    String? fontFamily,
    String? alignment,
    String size = 'M',
    Color? color,
  }) {
    if (state.isWipeLocked || state.isReadOnly) return;
    final index = state.annotations.indexWhere((a) => a.id == annotationId);
    if (index == -1) return;

    _pushUndoSnapshot();

    final original = state.annotations[index];
    final origin = original.points.isNotEmpty ? original.points.first : const Point2D(0.5, 0.5);
    final chosenFont = fontFamily ?? state.activeFontFamily;
    final chosenAlignment = alignment ?? state.activeTextAlignment;

    final newTextAnnotation = AnnotationItem(
      id: 'lbl-${DateTime.now().microsecondsSinceEpoch}',
      type: AnnotationType.text,
      layer: original.layer,
      color: color ?? original.color,
      strokeWidth: 1.5,
      points: [origin],
      text: text,
      author: state.currentUser,
      size: size,
      metadata: {
        'fontFamily': chosenFont,
        'alignment': chosenAlignment,
      },
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    final updated = List<AnnotationItem>.from(state.annotations);
    updated[index] = newTextAnnotation;
    state = state.copyWith(
      annotations: updated,
      selectedAnnotationId: newTextAnnotation.id,
      hasUnsavedChanges: true,
      canUndo: true,
    );
  }

  void moveAnnotation(String id, Point2D newPos) {
    if (state.isWipeLocked || state.isReadOnly) return;
    final index = state.annotations.indexWhere((a) => a.id == id);
    if (index == -1) return;

    final item = state.annotations[index];
    if (item.metadata?['isLocked'] == true) return;
    if (!state.isAdmin && item.author != null && item.author != state.currentUser) return;

    final updated = List<AnnotationItem>.from(state.annotations);

    if (item.type == AnnotationType.text ||
        item.type == AnnotationType.noteBox ||
        item.type == AnnotationType.stamp ||
        item.type == AnnotationType.photoPin ||
        item.points.length == 1) {
      updated[index] = item.copyWith(points: [newPos], updatedAt: DateTime.now());
    } else if (item.points.isNotEmpty) {
      final origin = item.points.first;
      final dx = newPos.x - origin.x;
      final dy = newPos.y - origin.y;
      final shifted = item.points.map((p) => Point2D((p.x + dx).clamp(0.0, 1.0), (p.y + dy).clamp(0.0, 1.0))).toList();
      updated[index] = item.copyWith(points: shifted, updatedAt: DateTime.now());
    }

    state = state.copyWith(annotations: updated);
  }

  void moveLabel(String id, Point2D newPos) => moveAnnotation(id, newPos);

  void finishMoveLabel() {
    if (state.isWipeLocked || state.isReadOnly) return;
    _triggerAutosave();
    state = state.copyWith(hasUnsavedChanges: true, canUndo: true);
  }

  void deleteSelectedLabel() {
    if (state.isWipeLocked || state.isReadOnly || state.selectedAnnotationId == null) return;
    final item = state.annotations.where((a) => a.id == state.selectedAnnotationId).firstOrNull;
    if (item != null) {
      if (item.type == AnnotationType.stamp || item.metadata?['isLocked'] == true) return;
      if (!state.isAdmin && item.author != null && item.author != state.currentUser) return;
    }

    _pushUndoSnapshot();
    final updated = state.annotations.where((a) => a.id != state.selectedAnnotationId).toList();
    state = state.copyWith(
      annotations: updated,
      clearSelectedId: true,
    );
  }

  // --- Undo & Redo ---

  void undo() {
    if (state.isWipeLocked || state.isReadOnly || _undoStack.isEmpty) return;

    if (state.annotations.isNotEmpty && state.annotations.last.rawPoints != null) {
      _redoStack.add(List.from(state.annotations));
      final last = state.annotations.last;
      final restored = last.copyWith(
        type: AnnotationType.stroke,
        points: last.rawPoints,
        clearRawPoints: true,
        updatedAt: DateTime.now(),
      );
      final updated = List<AnnotationItem>.from(state.annotations)..removeLast()..add(restored);

      state = state.copyWith(
        annotations: updated,
        canUndo: true,
        canRedo: true,
      );
      _triggerAutosave();
      return;
    }

    _redoStack.add(List.from(state.annotations));
    final previous = _undoStack.removeLast();

    state = state.copyWith(
      annotations: previous,
      canUndo: _undoStack.isNotEmpty,
      canRedo: true,
      clearSelectedId: true,
    );

    _triggerAutosave();
  }

  void redo() {
    if (state.isWipeLocked || state.isReadOnly || _redoStack.isEmpty) return;

    _undoStack.add(List.from(state.annotations));
    final next = _redoStack.removeLast();

    state = state.copyWith(
      annotations: next,
      canUndo: true,
      canRedo: _redoStack.isNotEmpty,
      clearSelectedId: true,
    );

    _triggerAutosave();
  }

  void setPage(int page) {
    if (page == state.currentPage) return;
    saveNow();
    _loadPageMarkup(page);
  }

  void _triggerAutosave() {
    if (state.isReadOnly) return;
    _autosaveDebounce?.cancel();
    _autosaveDebounce = Timer(const Duration(milliseconds: 500), () {
      saveNow();
    });
  }

  Future<void> saveNow() async {
    if (state.isReadOnly) return;
    state = state.copyWith(isAutosaving: true);
    final pageMarkup = PageMarkup(
      drawingId: _drawing.id,
      pageNumber: state.currentPage,
      annotations: state.annotations,
      updatedAt: DateTime.now(),
    );

    await _repository.savePageMarkup(pageMarkup);
    if (!mounted) return;

    final now = DateTime.now();
    final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    state = state.copyWith(
      isAutosaving: false,
      hasUnsavedChanges: false,
      lastSavedTimestamp: timeStr,
    );
    await _recordAudit('MARKUP_SAVED', 'Sheet ${state.currentPage} (${state.annotations.length} items)');
  }

  @override
  void dispose() {
    _autosaveDebounce?.cancel();
    _holdToBeautifyTimer?.cancel();
    super.dispose();
  }
}

final markupEditorControllerProvider = StateNotifierProvider.autoDispose.family<
    MarkupEditorController, MarkupEditorState, DrawingFile>(
  (ref, drawing) {
    final repo = ref.watch(markupRepositoryProvider);
    final calRepo = ref.watch(calibrationRepositoryProvider);
    final auditRepo = ref.watch(fieldSessionRepositoryProvider);
    final prefs = ref.read(appPreferencesProvider);
    return MarkupEditorController(
      repo,
      drawing,
      calibrationRepository: calRepo,
      auditRepository: auditRepo,
      initialUserName: prefs.engineerName,
      initialUserRole: prefs.userRole,
      initialMeasurementUnit: prefs.defaultMeasurementUnit,
      initialStylusOnly: prefs.defaultStylusOnly,
      initialPressureEnabled: prefs.defaultPressureEnabled,
    );
  },
);
