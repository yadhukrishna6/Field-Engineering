import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/glove_mode_controller.dart';
import '../../../../core/theme/theme_controller.dart';
import '../../domain/models/annotation_item.dart';
import '../../domain/models/drawing_calibration.dart';
import '../../domain/models/drawing_file.dart';
import '../../domain/models/markup_layer.dart';
import '../../domain/models/snap_config.dart';
import '../../domain/models/stylus_config.dart';
import '../../domain/utils/field_calculator.dart';
import '../controllers/markup_editor_controller.dart';
import 'field_issues_sheet.dart';
import 'font_selector_sheet.dart';
import 'layers_panel.dart';
import 'pen_size_sheet.dart';
import 'quick_notes_sheet.dart';
import 'stamps_sheet.dart';

/// Context-sensitive properties panel for the FieldDraw markup editor.
///
/// Rendered as a collapsible right-hand docked panel (280dp) in Landscape tablet
/// mode, and inside a modal bottom sheet in Portrait mode.
class ToolPropertiesPanel extends ConsumerWidget {
  final DrawingFile drawing;
  final MarkupEditorState state;
  final MarkupEditorController controller;
  final bool isBottomSheet;
  final VoidCallback onCollapseOrClose;
  final VoidCallback onOpenRevisionCompare;
  final VoidCallback? onEditJobNumber;

  const ToolPropertiesPanel({
    super.key,
    required this.drawing,
    required this.state,
    required this.controller,
    required this.onCollapseOrClose,
    required this.onOpenRevisionCompare,
    this.isBottomSheet = false,
    this.onEditJobNumber,
  });

  static Future<void> showAsBottomSheet(
    BuildContext context, {
    required DrawingFile drawing,
    required MarkupEditorState state,
    required MarkupEditorController controller,
    required VoidCallback onOpenRevisionCompare,
    VoidCallback? onEditJobNumber,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Consumer(
        builder: (context, ref, _) {
          final liveState = ref.watch(markupEditorControllerProvider(drawing));
          return FractionallySizedBox(
            heightFactor: 0.72,
            child: ToolPropertiesPanel(
              drawing: drawing,
              state: liveState,
              controller: controller,
              isBottomSheet: true,
              onCollapseOrClose: () => Navigator.of(ctx).pop(),
              onOpenRevisionCompare: () {
                Navigator.of(ctx).pop();
                onOpenRevisionCompare();
              },
              onEditJobNumber: onEditJobNumber == null
                  ? null
                  : () {
                      Navigator.of(ctx).pop();
                      onEditJobNumber();
                    },
            ),
          );
        },
      ),
    );
  }

  String _colorMeaning(Color color) {
    if (color == AppColors.inkRed || color == AppColors.outdoorInkRed) {
      return 'Revision / Delete';
    } else if (color == AppColors.inkBlue || color == AppColors.outdoorInkBlue) {
      return 'Verify / Relocate';
    } else if (color == AppColors.inkGreen || color == AppColors.outdoorInkGreen) {
      return 'Approved / Dim.';
    } else if (color == AppColors.inkOrange || color == AppColors.outdoorInkOrange) {
      return 'Add / Hold';
    } else if (color == AppColors.inkDark || color == AppColors.outdoorInkDark) {
      return 'General / Neutral';
    }
    return 'Markup Color';
  }

  String _activeToolTitle() {
    switch (state.selectedTool) {
      case MarkupTool.pen:
        return 'Pen Settings';
      case MarkupTool.marker:
        return 'Marker Settings';
      case MarkupTool.highlighter:
        return 'Highlighter Settings';
      case MarkupTool.strikeOut:
        return 'Strike-Out Settings';
      case MarkupTool.shapes:
        return 'Shape Settings';
      case MarkupTool.text:
        return 'Text Settings';
      case MarkupTool.quickNote:
        return 'Quick Note Settings';
      case MarkupTool.noteBox:
        return 'Note Box Settings';
      case MarkupTool.stamp:
        return 'Stamp & Seal';
      case MarkupTool.photo:
        return 'Photo Evidence';
      case MarkupTool.measure:
        return 'Measurement Settings';
      case MarkupTool.calibrate:
        return 'Scale Calibration';
      case MarkupTool.callout:
        return 'Numbered Callouts';
      case MarkupTool.eraser:
        return 'Eraser Settings';
      default:
        return 'Tool Settings';
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeState = ref.watch(themeControllerProvider);
    final gloveState = ref.watch(gloveModeProvider);
    final isOutdoor = themeState.isOutdoorActive;
    final isDark = themeState.isDarkActive;
    final isGlove = gloveState.isGloveMode;

    final surfaceColor = isOutdoor
        ? AppColors.outdoorSurface
        : (isDark ? AppColors.darkSurface : AppColors.lightSurface);
    final outlineColor = isOutdoor
        ? AppColors.outdoorOutline
        : (isDark ? AppColors.darkOutline : AppColors.lightOutline);
    final textColor = isOutdoor
        ? AppColors.outdoorText
        : (isDark ? AppColors.darkText : AppColors.lightText);
    final secondaryTextColor = isOutdoor
        ? AppColors.outdoorSecondaryText
        : (isDark ? AppColors.darkSecondaryText : AppColors.lightSecondaryText);
    final primaryColor = isOutdoor
        ? AppColors.outdoorPrimary
        : (isDark ? AppColors.darkPrimary : AppColors.lightPrimary);

    final selectedAnn = state.selectedAnnotationId != null
        ? state.annotations
            .where((a) => a.id == state.selectedAnnotationId)
            .firstOrNull
        : null;

    final borderSide = BorderSide(color: outlineColor, width: isOutdoor ? 1.5 : 1.0);

    return Container(
      width: isBottomSheet ? double.infinity : 284,
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: isBottomSheet
            ? const BorderRadius.vertical(top: Radius.circular(20))
            : BorderRadius.zero,
        border: isBottomSheet
            ? Border(top: borderSide)
            : Border(left: borderSide),
        boxShadow: isBottomSheet
            ? const [BoxShadow(color: Colors.black26, blurRadius: 16, offset: Offset(0, -4))]
            : null,
      ),
      child: SafeArea(
        top: false,
        left: false,
        child: Column(
          children: [
            if (isBottomSheet) ...[
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: secondaryTextColor.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
            // Header with Collapse/Close button
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 6, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      state.rightPanelTab == 1
                          ? 'Layers & Review'
                          : (state.rightPanelTab == 2
                              ? 'Drawing Info'
                              : (selectedAnn != null ? 'Selected Item' : _activeToolTitle())),
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: isOutdoor ? 14 : 13,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: isBottomSheet ? 'Close' : 'Collapse Properties Panel',
                    icon: Icon(
                      isBottomSheet ? Icons.close_rounded : Icons.chevron_right_rounded,
                      color: textColor,
                      size: isGlove ? 26 : 20,
                    ),
                    constraints: BoxConstraints(
                      minWidth: isGlove ? 48 : 36,
                      minHeight: isGlove ? 48 : 36,
                    ),
                    onPressed: onCollapseOrClose,
                  ),
                ],
              ),
            ),

            // 3-Tab Switcher: Tool | Layers | Info
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: isOutdoor
                      ? AppColors.outdoorChip
                      : (isDark ? AppColors.darkChip : AppColors.lightChip),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: outlineColor, width: isOutdoor ? 1.2 : 0.8),
                ),
                child: Row(
                  children: [
                    _buildTabButton(0, 'Tool', Icons.tune_rounded, primaryColor, textColor, surfaceColor, isGlove),
                    _buildTabButton(1, 'Layers', Icons.layers_rounded, primaryColor, textColor, surfaceColor, isGlove),
                    _buildTabButton(2, 'Info', Icons.info_outline_rounded, primaryColor, textColor, surfaceColor, isGlove),
                  ],
                ),
              ),
            ),
            Divider(color: outlineColor, height: 10, thickness: isOutdoor ? 1.2 : 0.8),

            // Tab Body
            Expanded(
              child: state.rightPanelTab == 1
                  ? SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                      child: LayersPanel(
                        embedded: true,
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
                        onOpenRevisionCompare: onOpenRevisionCompare,
                        onClose: onCollapseOrClose,
                      ),
                    )
                  : state.rightPanelTab == 2
                      ? _buildInfoTab(
                          textColor: textColor,
                          secondaryTextColor: secondaryTextColor,
                          primaryColor: primaryColor,
                          outlineColor: outlineColor,
                          isOutdoor: isOutdoor,
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(12, 6, 12, 18),
                          child: selectedAnn != null
                              ? _buildSelectedAnnotationSection(
                                  selectedAnn,
                                  textColor: textColor,
                                  secondaryTextColor: secondaryTextColor,
                                  primaryColor: primaryColor,
                                  outlineColor: outlineColor,
                                  activeColors: themeState.colorPresets,
                                  isOutdoor: isOutdoor,
                                  isGlove: isGlove,
                                )
                              : _buildContextToolSection(
                                  context,
                                  textColor: textColor,
                                  secondaryTextColor: secondaryTextColor,
                                  primaryColor: primaryColor,
                                  outlineColor: outlineColor,
                                  activeColors: themeState.colorPresets,
                                  isOutdoor: isOutdoor,
                                  isDark: isDark,
                                  isGlove: isGlove,
                                ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabButton(
    int index,
    String label,
    IconData icon,
    Color primaryColor,
    Color textColor,
    Color surfaceColor,
    bool isGlove,
  ) {
    final isSelected = state.rightPanelTab == index;
    return Expanded(
      child: InkWell(
        onTap: () => controller.setRightPanelTab(index),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: BoxConstraints(minHeight: isGlove ? 42 : 34),
          decoration: BoxDecoration(
            color: isSelected ? surfaceColor : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: isSelected
                ? const [BoxShadow(color: Colors.black12, blurRadius: 3, offset: Offset(0, 1))]
                : null,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 13, color: isSelected ? primaryColor : textColor.withOpacity(0.65)),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    color: isSelected ? primaryColor : textColor.withOpacity(0.75),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(String text, Color color) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 6),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.7,
          color: color,
        ),
      ),
    );
  }

  Widget _buildColorGrid({
    required List<Color> colors,
    required Color selectedColor,
    required ValueChanged<Color> onSelect,
    required Color primaryColor,
    required Color outlineColor,
    required Color secondaryTextColor,
    required bool isGlove,
  }) {
    final dotSize = isGlove ? 40.0 : 32.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: isGlove ? 10 : 8,
          runSpacing: isGlove ? 10 : 8,
          children: colors.map((color) {
            final isSelected = selectedColor.value == color.value;
            return Tooltip(
              message: _colorMeaning(color),
              child: InkWell(
                onTap: () => onSelect(color),
                borderRadius: BorderRadius.circular(dotSize / 2),
                child: Container(
                  width: dotSize,
                  height: dotSize,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? primaryColor : outlineColor,
                      width: isSelected ? 3.0 : 1.2,
                    ),
                  ),
                  child: isSelected
                      ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                      : null,
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 6),
        Text(
          'Meaning: ${_colorMeaning(selectedColor)}',
          style: TextStyle(fontSize: 11, color: secondaryTextColor, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  Widget _buildThicknessControls({
    required double currentWidth,
    required Color activeColor,
    required ValueChanged<double> onChanged,
    required Color primaryColor,
    required Color outlineColor,
    required Color textColor,
    required Color secondaryTextColor,
    required bool isOutdoor,
    required bool isGlove,
  }) {
    final minW = isGlove ? PenSizeSheet.gloveMinWidth : PenSizeSheet.minWidth;
    final clamped = currentWidth.clamp(minW, PenSizeSheet.maxWidth).toDouble();
    final divisions = ((PenSizeSheet.maxWidth - minW) * 2).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Pen Size',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: textColor),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: primaryColor.withOpacity(0.14),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: primaryColor.withOpacity(0.45)),
              ),
              child: Text(
                '${PenSizeSheet.formatSize(clamped)} · ${PenSizeSheet.labelForSize(clamped)}',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: primaryColor),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: PenSizeSheet.presets.map((preset) {
            final isDisabled = isGlove && preset.width < PenSizeSheet.gloveMinWidth;
            final isSelected = (clamped - preset.width).abs() < 0.01;
            return InkWell(
              onTap: isDisabled ? null : () => onChanged(preset.width),
              borderRadius: BorderRadius.circular(8),
              child: Opacity(
                opacity: isDisabled ? 0.35 : 1.0,
                child: Container(
                  constraints: BoxConstraints(minHeight: isGlove ? 42 : 34, minWidth: 46),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isSelected ? primaryColor.withOpacity(0.18) : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isSelected ? primaryColor : outlineColor,
                      width: isSelected ? 1.8 : (isOutdoor ? 1.3 : 1.0),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        preset.label,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: isSelected ? primaryColor : textColor,
                        ),
                      ),
                      Text(
                        PenSizeSheet.formatSize(preset.width),
                        style: TextStyle(fontSize: 9, color: secondaryTextColor),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 4),
        SliderTheme(
          data: SliderThemeData(
            trackHeight: isOutdoor ? 5 : 4,
            thumbShape: RoundSliderThumbShape(enabledThumbRadius: isGlove ? 11 : 8),
            activeTrackColor: primaryColor,
            inactiveTrackColor: outlineColor.withOpacity(0.5),
            thumbColor: primaryColor,
          ),
          child: Slider(
            value: clamped,
            min: minW,
            max: PenSizeSheet.maxWidth,
            divisions: divisions > 0 ? divisions : null,
            onChanged: onChanged,
          ),
        ),
        if (isGlove)
          Text(
            'Glove Mode enforces min 4px.',
            style: TextStyle(fontSize: 10, color: primaryColor, fontWeight: FontWeight.w600),
          ),
      ],
    );
  }

  Widget _buildActiveLayerDropdown({
    required MarkupLayer value,
    required ValueChanged<MarkupLayer> onChanged,
    required Color textColor,
    required Color outlineColor,
    required Color primaryColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: outlineColor),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<MarkupLayer>(
          value: value,
          isExpanded: true,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textColor),
          icon: Icon(Icons.arrow_drop_down_rounded, color: primaryColor),
          items: MarkupLayer.values
              .where((l) => l != MarkupLayer.originalDrawing && l != MarkupLayer.previousRevision)
              .map((layer) => DropdownMenuItem(
                    value: layer,
                    child: Text(layer.displayName),
                  ))
              .toList(),
          onChanged: (l) {
            if (l != null) onChanged(l);
          },
        ),
      ),
    );
  }

  Widget _buildContextToolSection(
    BuildContext context, {
    required Color textColor,
    required Color secondaryTextColor,
    required Color primaryColor,
    required Color outlineColor,
    required List<Color> activeColors,
    required bool isOutdoor,
    required bool isDark,
    required bool isGlove,
  }) {
    final tool = state.selectedTool;

    if (tool == MarkupTool.pen ||
        tool == MarkupTool.marker ||
        tool == MarkupTool.highlighter ||
        tool == MarkupTool.strikeOut) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionLabel('Color', secondaryTextColor),
          _buildColorGrid(
            colors: activeColors,
            selectedColor: state.activeColor,
            onSelect: (c) => controller.setColor(c),
            primaryColor: primaryColor,
            outlineColor: outlineColor,
            secondaryTextColor: secondaryTextColor,
            isGlove: isGlove,
          ),
          _sectionLabel('Thickness', secondaryTextColor),
          _buildThicknessControls(
            currentWidth: state.activeStrokeWidth,
            activeColor: state.activeColor,
            onChanged: (w) => controller.setStrokeWidth(w),
            primaryColor: primaryColor,
            outlineColor: outlineColor,
            textColor: textColor,
            secondaryTextColor: secondaryTextColor,
            isOutdoor: isOutdoor,
            isGlove: isGlove,
          ),
          if (tool == MarkupTool.pen || tool == MarkupTool.marker) ...[
            _sectionLabel('Active Stylus & Pressure', secondaryTextColor),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text('Pressure Sensitivity', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textColor)),
              subtitle: Text(
                state.stylusConfig.variablePressureDetected
                    ? 'Active stylus pressure detected'
                    : (state.stylusConfig.stylusHardwareDetected
                        ? 'Constant pressure fallback active'
                        : 'Graceful fallback until stylus touches'),
                style: TextStyle(fontSize: 10, color: secondaryTextColor),
              ),
              activeColor: primaryColor,
              value: state.stylusConfig.pressureSensitivityEnabled,
              onChanged: (_) => controller.togglePressureSensitivity(),
            ),
            if (state.stylusConfig.pressureSensitivityEnabled) ...[
              const SizedBox(height: 4),
              Row(
                children: PressureCurve.values.map((curve) {
                  final selected = state.stylusConfig.pressureCurve == curve;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: InkWell(
                        onTap: () => controller.setPressureCurve(curve),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          constraints: BoxConstraints(minHeight: isGlove ? 40 : 32),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: selected ? primaryColor.withOpacity(0.18) : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: selected ? primaryColor : outlineColor),
                          ),
                          child: Text(
                            curve.label,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: selected ? primaryColor : textColor,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text('Stylus Button = Eraser', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textColor)),
              subtitle: Text('Side button or inverted nib erases', style: TextStyle(fontSize: 10, color: secondaryTextColor)),
              activeColor: primaryColor,
              value: state.stylusConfig.stylusButtonAsEraser,
              onChanged: (_) => controller.toggleStylusButtonAsEraser(),
            ),
          ],
          _sectionLabel('Target Layer', secondaryTextColor),
          _buildActiveLayerDropdown(
            value: state.activeLayer == MarkupLayer.originalDrawing ||
                    state.activeLayer == MarkupLayer.previousRevision
                ? MarkupLayer.markups
                : state.activeLayer,
            onChanged: (l) => controller.setActiveLayer(l),
            textColor: textColor,
            outlineColor: outlineColor,
            primaryColor: primaryColor,
          ),
        ],
      );
    }

    if (tool == MarkupTool.shapes) {
      final shapeOptions = [
        {'type': AnnotationType.line, 'label': 'Line', 'icon': Icons.horizontal_rule_rounded},
        {'type': AnnotationType.arrow, 'label': 'Arrow', 'icon': Icons.arrow_forward_rounded},
        {'type': AnnotationType.rectangle, 'label': 'Rect', 'icon': Icons.crop_square_rounded},
        {'type': AnnotationType.cloud, 'label': 'Cloud', 'icon': Icons.cloud_outlined},
        {'type': AnnotationType.circle, 'label': 'Circle', 'icon': Icons.circle_outlined},
        {'type': AnnotationType.ellipse, 'label': 'Ellipse', 'icon': Icons.panorama_fish_eye_rounded},
      ];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionLabel('Shape Type', secondaryTextColor),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: shapeOptions.map((opt) {
              final type = opt['type'] as AnnotationType;
              final isSelected = state.selectedShape == type;
              return InkWell(
                onTap: () => controller.selectShape(type),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  constraints: BoxConstraints(minHeight: isGlove ? 44 : 36),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: isSelected ? primaryColor.withOpacity(0.18) : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: isSelected ? primaryColor : outlineColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(opt['icon'] as IconData, size: 16, color: isSelected ? primaryColor : textColor),
                      const SizedBox(width: 4),
                      Text(
                        opt['label'] as String,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: isSelected ? primaryColor : textColor),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          _sectionLabel('Border Color', secondaryTextColor),
          _buildColorGrid(
            colors: activeColors,
            selectedColor: state.activeColor,
            onSelect: (c) => controller.setColor(c),
            primaryColor: primaryColor,
            outlineColor: outlineColor,
            secondaryTextColor: secondaryTextColor,
            isGlove: isGlove,
          ),
          _sectionLabel('Border Thickness', secondaryTextColor),
          _buildThicknessControls(
            currentWidth: state.activeStrokeWidth,
            activeColor: state.activeColor,
            onChanged: (w) => controller.setStrokeWidth(w),
            primaryColor: primaryColor,
            outlineColor: outlineColor,
            textColor: textColor,
            secondaryTextColor: secondaryTextColor,
            isOutdoor: isOutdoor,
            isGlove: isGlove,
          ),
          if (state.selectedShape == AnnotationType.rectangle ||
              state.selectedShape == AnnotationType.circle ||
              state.selectedShape == AnnotationType.ellipse ||
              state.selectedShape == AnnotationType.cloud) ...[
            _sectionLabel('Fill', secondaryTextColor),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text('Translucent Fill', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textColor)),
              activeColor: primaryColor,
              value: state.shapeFilled,
              onChanged: (_) => controller.toggleShapeFilled(),
            ),
            if (state.shapeFilled)
              Slider(
                value: state.shapeFillOpacity,
                min: 0.05,
                max: 0.5,
                activeColor: primaryColor,
                onChanged: (v) => controller.setShapeFillOpacity(v),
              ),
          ],
          _sectionLabel('Smart Snap Axis', secondaryTextColor),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text('Enable Smart Snap', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: textColor)),
            activeColor: primaryColor,
            value: state.snapConfig.isEnabled,
            onChanged: (v) => controller.setSnapConfig(state.snapConfig.copyWith(isEnabled: v)),
          ),
          Row(
            children: [
              Expanded(
                child: ChoiceChip(
                  label: const Text('30° Iso', style: TextStyle(fontSize: 11)),
                  selected: state.snapConfig.axisSet == SnapAxisSet.isometric,
                  onSelected: (_) => controller.setSnapConfig(
                    state.snapConfig.copyWith(isEnabled: true, axisSet: SnapAxisSet.isometric),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: ChoiceChip(
                  label: const Text('0°/90°', style: TextStyle(fontSize: 11)),
                  selected: state.snapConfig.axisSet == SnapAxisSet.orthogonal,
                  onSelected: (_) => controller.setSnapConfig(
                    state.snapConfig.copyWith(isEnabled: true, axisSet: SnapAxisSet.orthogonal),
                  ),
                ),
              ),
            ],
          ),
        ],
      );
    }

    if (tool == MarkupTool.text ||
        tool == MarkupTool.noteBox ||
        tool == MarkupTool.quickNote) {
      final activeFont = EngineeringFont.fromId(state.activeFontFamily);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionLabel('Font', secondaryTextColor),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: textColor,
              side: BorderSide(color: outlineColor),
              alignment: Alignment.centerLeft,
              minimumSize: Size.fromHeight(isGlove ? 48 : 40),
            ),
            icon: Icon(Icons.font_download_rounded, size: 18, color: primaryColor),
            label: Text(activeFont.displayName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            onPressed: () => FontSelectorSheet.show(
              context,
              activeFontId: state.activeFontFamily,
              activeAlignment: state.activeTextAlignment,
              isDark: isDark,
              isOutdoor: isOutdoor,
              onSelectFont: (id) => controller.setActiveFont(id),
              onSelectAlignment: (a) => controller.setTextAlignment(a),
            ),
          ),
          _sectionLabel('Font Size', secondaryTextColor),
          Row(
            children: ['S', 'M', 'L'].map((sz) {
              final selected = state.activeLabelSize == sz;
              final pts = sz == 'S' ? '11pt' : (sz == 'L' ? '18pt' : '14pt');
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: InkWell(
                    onTap: () => controller.setLabelSize(sz),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      constraints: BoxConstraints(minHeight: isGlove ? 46 : 38),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected ? primaryColor.withOpacity(0.18) : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: selected ? primaryColor : outlineColor),
                      ),
                      child: Text(
                        '$sz ($pts)',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: selected ? primaryColor : textColor,
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          _sectionLabel('Alignment', secondaryTextColor),
          Row(
            children: [
              ('left', Icons.format_align_left_rounded, 'Left'),
              ('center', Icons.format_align_center_rounded, 'Center'),
              ('right', Icons.format_align_right_rounded, 'Right'),
            ].map((entry) {
              final selected = state.activeTextAlignment == entry.$1;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: InkWell(
                    onTap: () => controller.setTextAlignment(entry.$1),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      constraints: BoxConstraints(minHeight: isGlove ? 44 : 36),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: selected ? primaryColor.withOpacity(0.18) : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: selected ? primaryColor : outlineColor),
                      ),
                      child: Icon(entry.$2, size: 18, color: selected ? primaryColor : textColor),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          _sectionLabel('Text Color', secondaryTextColor),
          _buildColorGrid(
            colors: activeColors,
            selectedColor: state.activeColor,
            onSelect: (c) => controller.setColor(c),
            primaryColor: primaryColor,
            outlineColor: outlineColor,
            secondaryTextColor: secondaryTextColor,
            isGlove: isGlove,
          ),
          if (tool == MarkupTool.quickNote) ...[
            _sectionLabel('Quick Note Preset', secondaryTextColor),
            ...QuickNoteType.values.map((q) {
              final isSelected = state.activeQuickNoteType == q;
              final qColor = q.getColor(isOutdoor);
              return Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: InkWell(
                  onTap: () => controller.setQuickNoteType(q, isOutdoor),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected ? qColor.withOpacity(0.15) : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: isSelected ? qColor : outlineColor),
                    ),
                    child: Row(
                      children: [
                        Icon(q.icon, size: 16, color: qColor),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            q.label,
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: textColor),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
        ],
      );
    }

    if (tool == MarkupTool.stamp) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionLabel('Active Stamp / Seal', secondaryTextColor),
          Text(
            state.activeStampType?.title ?? 'Tap canvas to place stamp',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: textColor),
          ),
          const SizedBox(height: 10),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              minimumSize: Size.fromHeight(isGlove ? 48 : 40),
            ),
            icon: const Icon(Icons.approval_rounded, size: 18),
            label: const Text('Browse Stamps & Seals'),
            onPressed: () async {
              final stamp = await StampsSheet.show(
                context,
                isOutdoor: isOutdoor,
                isDark: isDark,
                onApplyStandardSet: () => controller.applyStandardTitleBlockSealSet(),
              );
              if (stamp != null) {
                controller.setStampType(stamp, isOutdoor);
              }
            },
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3E0),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFFFB74D)),
            ),
            child: const Text(
              'Visual stamps do not replace certified digital signatures or licensed PE sign-off.',
              style: TextStyle(fontSize: 10.5, color: Color(0xFFE65100), fontWeight: FontWeight.w600),
            ),
          ),
        ],
      );
    }

    if (tool == MarkupTool.measure || tool == MarkupTool.calibrate) {
      final cal = state.calibration;
      final isCalibrated = cal != null && cal.isValid;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionLabel('Calibration Status', secondaryTextColor),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isCalibrated
                  ? const Color(0xFF2E7D32).withOpacity(0.12)
                  : const Color(0xFFFFF3E0),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isCalibrated ? const Color(0xFF2E7D32) : const Color(0xFFE65100),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isCalibrated ? 'Calibrated (Sheet ${cal.pageNumber})' : 'Not Calibrated',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isCalibrated ? const Color(0xFF1F6B2D) : const Color(0xFFE65100),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isCalibrated
                      ? 'Ref: ${state.activeMeasurementUnit.formatFromMm(cal.realDistanceMm, precision: state.measurementPrecision)}'
                      : 'Tap "Calibrate 2 Points" and pick two points of a known dimension.',
                  style: TextStyle(fontSize: 11, color: textColor),
                ),
                if (cal?.isRasterWarning == true || !drawing.isPdf) ...[
                  const SizedBox(height: 4),
                  const Text(
                    'Raster/scanned drawing warning: verify distortion.',
                    style: TextStyle(fontSize: 10, color: Color(0xFFE65100), fontWeight: FontWeight.w600),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: Colors.white,
              minimumSize: Size.fromHeight(isGlove ? 48 : 38),
            ),
            icon: const Icon(Icons.straighten_rounded, size: 18),
            label: Text(
              tool == MarkupTool.calibrate ? 'Tap Point A, then B' : 'Calibrate 2 Points',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
            onPressed: () {
              controller.setPendingCalibrationStart(null);
              controller.selectTool(MarkupTool.calibrate);
            },
          ),
          if (isCalibrated) ...[
            const SizedBox(height: 6),
            TextButton.icon(
              icon: const Icon(Icons.clear_rounded, size: 16),
              label: const Text('Clear Calibration', style: TextStyle(fontSize: 11)),
              onPressed: () => controller.clearCalibration(),
            ),
          ],
          _sectionLabel('Display Unit', secondaryTextColor),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: MeasurementUnit.values.map((unit) {
              final selected = state.activeMeasurementUnit == unit;
              return ChoiceChip(
                label: Text(unit.symbol, style: const TextStyle(fontSize: 11)),
                selected: selected,
                onSelected: (_) => controller.setMeasurementUnit(unit),
              );
            }).toList(),
          ),
          _sectionLabel('Precision', secondaryTextColor),
          Row(
            children: [0, 1, 2].map((p) {
              final selected = state.measurementPrecision == p;
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: ChoiceChip(
                    label: Text('$p dec', style: const TextStyle(fontSize: 11)),
                    selected: selected,
                    onSelected: (_) => controller.setMeasurementPrecision(p),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.blueGrey.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              FieldCalculator.disclaimer,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      );
    }

    if (tool == MarkupTool.callout) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionLabel('Next Callout Number', secondaryTextColor),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: primaryColor.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: primaryColor),
            ),
            child: Row(
              children: [
                Icon(Icons.pin_drop_rounded, color: primaryColor),
                const SizedBox(width: 8),
                Text(
                  state.nextCalloutRef,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: primaryColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap anywhere on the drawing to place a numbered engineering callout with leader line. Tap an existing callout to log/view a Field Issue.',
            style: TextStyle(fontSize: 11.5, color: textColor),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: primaryColor,
              side: BorderSide(color: primaryColor),
              minimumSize: Size.fromHeight(isGlove ? 48 : 38),
            ),
            icon: const Icon(Icons.report_problem_outlined, size: 18),
            label: const Text('Open Field Issues'),
            onPressed: () => FieldIssuesSheet.show(
              context,
              currentDrawing: drawing,
              currentPage: state.currentPage,
              isOutdoor: isOutdoor,
              isDark: isDark,
            ),
          ),
        ],
      );
    }

    if (tool == MarkupTool.photo) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sectionLabel('Photo Evidence Pin', secondaryTextColor),
          Text(
            'Tap any location on the drawing to attach a compressed field photo with GPS coordinates and caption.',
            style: TextStyle(fontSize: 12, color: textColor),
          ),
          const SizedBox(height: 8),
          Text(
            'Tap an existing camera pin on the drawing to preview or delete it.',
            style: TextStyle(fontSize: 11, color: secondaryTextColor),
          ),
        ],
      );
    }

    // Eraser / default
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionLabel('Whole-Item Eraser', secondaryTextColor),
        Text(
          'Tap or drag across any stroke, shape, or label to delete the entire item. Locked stamps and approved drawings are protected.',
          style: TextStyle(fontSize: 12, color: textColor),
        ),
        const SizedBox(height: 10),
        Text(
          'Tip: Active stylus side button or inverted eraser end automatically erases without leaving your drawing tool.',
          style: TextStyle(fontSize: 11, color: secondaryTextColor),
        ),
      ],
    );
  }

  Widget _buildSelectedAnnotationSection(
    AnnotationItem ann, {
    required Color textColor,
    required Color secondaryTextColor,
    required Color primaryColor,
    required Color outlineColor,
    required List<Color> activeColors,
    required bool isOutdoor,
    required bool isGlove,
  }) {
    final isLocked = ann.type == AnnotationType.stamp || ann.metadata?['isLocked'] == true;
    final canEdit = !state.isReadOnly &&
        !isLocked &&
        (state.isAdmin || ann.author == null || ann.author == state.currentUser);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionLabel('Selected Annotation', secondaryTextColor),
        _infoRow('Type', ann.type.code.toUpperCase(), textColor, secondaryTextColor),
        if (ann.author != null) _infoRow('Author', ann.author!, textColor, secondaryTextColor),
        if (ann.text != null && ann.text!.isNotEmpty)
          _infoRow('Text', ann.text!, textColor, secondaryTextColor),
        if (ann.pointPressures != null && ann.pointPressures!.isNotEmpty)
          _infoRow('Input', 'Active Stylus (Pressure)', textColor, secondaryTextColor),
        if (canEdit) ...[
          _sectionLabel('Color', secondaryTextColor),
          _buildColorGrid(
            colors: activeColors,
            selectedColor: ann.color,
            onSelect: (c) => controller.setColor(c),
            primaryColor: primaryColor,
            outlineColor: outlineColor,
            secondaryTextColor: secondaryTextColor,
            isGlove: isGlove,
          ),
          if (ann.type != AnnotationType.text && ann.type != AnnotationType.noteBox) ...[
            _sectionLabel('Thickness', secondaryTextColor),
            _buildThicknessControls(
              currentWidth: ann.strokeWidth,
              activeColor: ann.color,
              onChanged: (w) => controller.updateSelectedAnnotationStrokeWidth(w),
              primaryColor: primaryColor,
              outlineColor: outlineColor,
              textColor: textColor,
              secondaryTextColor: secondaryTextColor,
              isOutdoor: isOutdoor,
              isGlove: isGlove,
            ),
          ],
          _sectionLabel('Layer', secondaryTextColor),
          _buildActiveLayerDropdown(
            value: ann.layer == MarkupLayer.originalDrawing ||
                    ann.layer == MarkupLayer.previousRevision
                ? MarkupLayer.markups
                : ann.layer,
            onChanged: (l) => controller.updateSelectedAnnotationLayer(l),
            textColor: textColor,
            outlineColor: outlineColor,
            primaryColor: primaryColor,
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.redAccent.shade700,
              side: BorderSide(color: Colors.redAccent.shade700),
              minimumSize: Size.fromHeight(isGlove ? 48 : 40),
            ),
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Delete Item'),
            onPressed: () => controller.deleteSelectedLabel(),
          ),
        ] else ...[
          const SizedBox(height: 10),
          Text(
            isLocked
                ? 'This item is locked for integrity.'
                : 'Read-only: cannot modify this annotation.',
            style: TextStyle(fontSize: 11, color: secondaryTextColor, fontStyle: FontStyle.italic),
          ),
        ],
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => controller.selectAnnotation(null),
          child: Text('Deselect', style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  Widget _buildInfoTab({
    required Color textColor,
    required Color secondaryTextColor,
    required Color primaryColor,
    required Color outlineColor,
    required bool isOutdoor,
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 18),
      children: [
        _sectionLabel('Drawing', secondaryTextColor),
        _infoRow('Name', drawing.name, textColor, secondaryTextColor),
        _infoRow('DWG #', drawing.drawingNumber ?? '—', textColor, secondaryTextColor),
        _infoRow('Revision', drawing.revision ?? 'REV 0', textColor, secondaryTextColor),
        _infoRow('Job #', state.fullJobNumber, textColor, secondaryTextColor),
        _infoRow('Sheets', '${state.currentPage} / ${drawing.pageCount}', textColor, secondaryTextColor),
        _infoRow('Status', state.isApproved ? 'APPROVED (Read-Only)' : 'Draft / Field Markup', textColor, secondaryTextColor),
        _infoRow('Role', state.userRole.displayName, textColor, secondaryTextColor),
        if (onEditJobNumber != null) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: primaryColor,
              side: BorderSide(color: primaryColor, width: isOutdoor ? 1.5 : 1.0),
            ),
            icon: const Icon(Icons.edit_rounded, size: 16),
            label: const Text('Edit Job Suffix', style: TextStyle(fontSize: 12)),
            onPressed: onEditJobNumber,
          ),
        ],
        _sectionLabel('Stylus Diagnostics', secondaryTextColor),
        _infoRow('Input Mode', state.allowFingerDrawing ? 'Touch Ink' : 'Stylus Only (Palm Safe)', textColor, secondaryTextColor),
        _infoRow('Stylus Seen', state.stylusConfig.stylusHardwareDetected ? 'Yes' : 'Not yet', textColor, secondaryTextColor),
        _infoRow('Pressure', state.stylusConfig.variablePressureDetected ? 'Variable (HW)' : 'Fallback (Fixed)', textColor, secondaryTextColor),
        _infoRow('Curve', state.stylusConfig.pressureCurve.label, textColor, secondaryTextColor),
        _sectionLabel('Annotations (This Sheet)', secondaryTextColor),
        _infoRow('Total Items', '${state.annotations.length}', textColor, secondaryTextColor),
        _infoRow('Visible', '${state.visibleAnnotations.length}', textColor, secondaryTextColor),
        _infoRow('Conflicts', '${state.conflictCopies.length}', textColor, secondaryTextColor),
        _sectionLabel('Audit Trail (${state.auditLogs.length})', secondaryTextColor),
        if (state.auditLogs.isEmpty)
          Text(
            'No audit entries recorded yet.',
            style: TextStyle(fontSize: 11, color: secondaryTextColor, fontStyle: FontStyle.italic),
          )
        else
          ...state.auditLogs.take(8).map(
                (entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: outlineColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${entry.action} · ${entry.author}',
                          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: primaryColor),
                        ),
                        const SizedBox(height: 2),
                        Text(entry.details, style: TextStyle(fontSize: 10.5, color: textColor)),
                        Text(
                          entry.timestamp.toLocal().toString().substring(0, 16),
                          style: TextStyle(fontSize: 9.5, color: secondaryTextColor),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
      ],
    );
  }

  Widget _infoRow(String label, String value, Color textColor, Color secondaryTextColor) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 82,
            child: Text(
              label,
              style: TextStyle(fontSize: 11, color: secondaryTextColor, fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(fontSize: 11.5, color: textColor, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}
