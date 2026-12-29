import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/glove_mode_controller.dart';
import '../../../../core/theme/theme_controller.dart';
import '../controllers/markup_editor_controller.dart';
import 'font_selector_sheet.dart';
import 'pen_size_sheet.dart';
import 'quick_notes_sheet.dart';
import 'stamps_sheet.dart';

class MarkupBottomToolbar extends ConsumerWidget {
  final MarkupEditorState state;
  final MarkupEditorController controller;
  final VoidCallback onResetZoom;
  final VoidCallback? onEditJobNumber;
  final int pageCount;
  final VoidCallback? onZoomIn;
  final VoidCallback? onZoomOut;
  final VoidCallback? onToggleFullscreen;
  final VoidCallback? onRotateCanvas;

  const MarkupBottomToolbar({
    super.key,
    required this.state,
    required this.controller,
    required this.onResetZoom,
    this.onEditJobNumber,
    this.pageCount = 1,
    this.onZoomIn,
    this.onZoomOut,
    this.onToggleFullscreen,
    this.onRotateCanvas,
  });

  String _getColorMeaningTooltip(Color color) {
    if (color == const Color(0xFFD03A33) || color == const Color(0xFFC62828)) {
      return 'Red - Revision / Delete / Replace';
    } else if (color == const Color(0xFF1E88E5) || color == const Color(0xFF185FA5)) {
      return 'Blue - Client Comment / Relocate / Verify';
    } else if (color == const Color(0xFF2E7D32) || color == const Color(0xFF1F6B2D)) {
      return 'Green - Approved / Dimension';
    } else if (color == const Color(0xFFE06A26) || color == const Color(0xFFC25E00)) {
      return 'Orange - Add / Hold / Caution';
    } else if (color == const Color(0xFF111111) || color == const Color(0xFF212121)) {
      return 'Black - General / Neutral';
    }
    return 'Color Preset';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeState = ref.watch(themeControllerProvider);
    final isOutdoor = themeState.isOutdoorActive;
    final isDark = themeState.isDarkActive;
    final gloveState = ref.watch(gloveModeProvider);
    final isGlove = gloveState.isGloveMode;
    final minTouchTarget = gloveState.minTouchTarget(isOutdoor);
    final iconSize = gloveState.iconSize(isOutdoor);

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

    final zoomPct = (state.zoomLevel * 100).toInt();
    final activeColorPresets = themeState.colorPresets;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: isGlove ? 8 : 12, vertical: isGlove ? 8 : 6),
      decoration: BoxDecoration(
        color: surfaceColor,
        border: Border(top: BorderSide(color: outlineColor, width: isOutdoor ? 1.5 : 1.0)),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, -1)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Left: Layers Toggle, Quick-Notes & Stamps Shortcut
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Layers Panel Toggle
                  InkWell(
                    onTap: () => controller.toggleLayersPanel(),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      constraints: BoxConstraints(minHeight: minTouchTarget, minWidth: minTouchTarget),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: state.isLayersPanelOpen ? primaryColor.withOpacity(0.18) : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: state.isLayersPanelOpen ? primaryColor : outlineColor,
                          width: isOutdoor ? 1.5 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.layers_rounded, size: iconSize - 4, color: state.isLayersPanelOpen ? primaryColor : textColor),
                          const SizedBox(width: 4),
                          Text(
                            'Layers',
                            style: TextStyle(
                              fontSize: isOutdoor ? 12 : 11,
                              fontWeight: FontWeight.bold,
                              color: state.isLayersPanelOpen ? primaryColor : textColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),

                  // Quick-Notes Button (Phase B)
                  InkWell(
                    onTap: () async {
                      final chosen = await QuickNotesSheet.show(context, isOutdoor: isOutdoor, isDark: isDark);
                      if (chosen != null) {
                        controller.setQuickNoteType(chosen, isOutdoor);
                      }
                    },
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      constraints: BoxConstraints(minHeight: minTouchTarget, minWidth: minTouchTarget),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: state.selectedTool == MarkupTool.quickNote ? primaryColor.withOpacity(0.18) : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: state.selectedTool == MarkupTool.quickNote ? primaryColor : outlineColor,
                          width: isOutdoor ? 1.5 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.bolt_rounded, size: iconSize - 4, color: state.selectedTool == MarkupTool.quickNote ? primaryColor : textColor),
                          const SizedBox(width: 4),
                          Text(
                            state.selectedTool == MarkupTool.quickNote && state.activeQuickNoteType != null
                                ? state.activeQuickNoteType!.label
                                : 'Quick Note',
                            style: TextStyle(
                              fontSize: isOutdoor ? 12 : 11,
                              fontWeight: FontWeight.bold,
                              color: state.selectedTool == MarkupTool.quickNote ? primaryColor : textColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),

                  // Stamps Button (Phase B)
                  InkWell(
                    onTap: () async {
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
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      constraints: BoxConstraints(minHeight: minTouchTarget, minWidth: minTouchTarget),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: state.selectedTool == MarkupTool.stamp ? primaryColor.withOpacity(0.18) : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: state.selectedTool == MarkupTool.stamp ? primaryColor : outlineColor,
                          width: isOutdoor ? 1.5 : 1.0,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.approval_rounded, size: iconSize - 4, color: state.selectedTool == MarkupTool.stamp ? primaryColor : textColor),
                          const SizedBox(width: 4),
                          Text(
                            'Stamps',
                            style: TextStyle(
                              fontSize: isOutdoor ? 12 : 11,
                              fontWeight: FontWeight.bold,
                              color: state.selectedTool == MarkupTool.stamp ? primaryColor : textColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),

                  // Downloaded Engineering Font & Alignment Selector Chip
                  Tooltip(
                    message: 'Active Lettering Font: ${EngineeringFont.fromId(state.activeFontFamily).displayName} (Tap to change font or alignment)',
                    child: InkWell(
                      onTap: () {
                        FontSelectorSheet.show(
                          context,
                          activeFontId: state.activeFontFamily,
                          activeAlignment: state.activeTextAlignment,
                          isDark: isDark,
                          isOutdoor: isOutdoor,
                          onSelectFont: (fontId) => controller.setActiveFont(fontId),
                          onSelectAlignment: (alignment) => controller.setTextAlignment(alignment),
                        );
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        constraints: BoxConstraints(minHeight: minTouchTarget, minWidth: minTouchTarget),
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                        decoration: BoxDecoration(
                          color: primaryColor.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: outlineColor,
                            width: isOutdoor ? 1.5 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.font_download_rounded, size: iconSize - 4, color: primaryColor),
                            const SizedBox(width: 4),
                            Text(
                              EngineeringFont.fromId(state.activeFontFamily).displayName,
                              style: TextStyle(
                                fontSize: isOutdoor ? 12 : 11,
                                fontWeight: FontWeight.bold,
                                color: textColor,
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(Icons.arrow_drop_down_rounded, size: 16, color: textColor.withOpacity(0.7)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(width: 12),

              // Center: Preset Color Dots with Tooltips + Pen Size Selector
              Row(
                mainAxisSize: MainAxisSize.min,
                children: activeColorPresets.map((color) {
                  final isSelected = state.activeColor.value == color.value;
                  final dotSize = isGlove ? 34.0 : (isOutdoor ? 30.0 : 26.0);

                  return Tooltip(
                    message: _getColorMeaningTooltip(color),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: isGlove ? 4 : 3),
                      child: InkWell(
                        onTap: () => controller.setColor(color),
                        borderRadius: BorderRadius.circular(dotSize / 2),
                        child: Container(
                          width: dotSize,
                          height: dotSize,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected ? primaryColor : (isOutdoor ? AppColors.outdoorOutline : Colors.black26),
                              width: isSelected ? 3.0 : 1.5,
                            ),
                            boxShadow: isSelected
                                ? [BoxShadow(color: primaryColor.withOpacity(0.4), blurRadius: 6, spreadRadius: 1)]
                                : null,
                          ),
                          child: isSelected
                              ? const Center(child: Icon(Icons.check_rounded, size: 16, color: Colors.white))
                              : null,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(width: 10),

              // Pen Size Selector Chip (explicitly mentions current px size)
              Tooltip(
                message: 'Pen Size: ${PenSizeSheet.formatSize(state.activeStrokeWidth)} (${PenSizeSheet.labelForSize(state.activeStrokeWidth)}). Tap to adjust.',
                child: InkWell(
                  onTap: () {
                    PenSizeSheet.show(
                      context,
                      initialWidth: state.activeStrokeWidth,
                      activeColor: state.activeColor,
                      isGloveMode: isGlove,
                      isDark: isDark,
                      isOutdoor: isOutdoor,
                      onWidthChanged: (width) => controller.setStrokeWidth(width),
                    );
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    constraints: BoxConstraints(minHeight: minTouchTarget, minWidth: minTouchTarget),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: primaryColor.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: outlineColor,
                        width: isOutdoor ? 1.5 : 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: Center(
                            child: Container(
                              width: (state.activeStrokeWidth * 1.4).clamp(4.0, 16.0),
                              height: (state.activeStrokeWidth * 1.4).clamp(4.0, 16.0),
                              decoration: BoxDecoration(
                                color: state.activeColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Pen: ${PenSizeSheet.formatSize(state.activeStrokeWidth)}',
                          style: TextStyle(
                            fontSize: isOutdoor ? 12 : 11,
                            fontWeight: FontWeight.bold,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(Icons.arrow_drop_down_rounded, size: 16, color: textColor.withOpacity(0.7)),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(width: 12),

              // Right: Job Number, Stylus Only (Palm Rejection), Glove Mode, Wipe Lock, Undo/Redo, Zoom
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Job Number Badge (Tap to edit dynamic last 3 digits)
                  if (onEditJobNumber != null) ...[
                    Tooltip(
                      message: 'Job Number: ${state.fullJobNumber} (Tap to change last 3 digits)',
                      child: InkWell(
                        onTap: onEditJobNumber,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          constraints: BoxConstraints(minHeight: minTouchTarget * 0.7),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: primaryColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: primaryColor.withOpacity(0.4), width: 1.0),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.tag_rounded, size: iconSize - 6, color: primaryColor),
                              const SizedBox(width: 3),
                              Text(
                                state.fullJobNumber,
                                style: TextStyle(
                                  fontSize: isOutdoor ? 11 : 10,
                                  fontWeight: FontWeight.w900,
                                  fontFamily: 'JetBrainsMono',
                                  color: primaryColor,
                                ),
                              ),
                              const SizedBox(width: 3),
                              Icon(Icons.edit_rounded, size: iconSize - 8, color: primaryColor.withOpacity(0.8)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],

                  // Palm Rejection / Stylus-Only Mode Toggle
                  Tooltip(
                    message: !state.allowFingerDrawing
                        ? 'Palm Rejection Active (Stylus Only draws, touch pans & zooms)'
                        : 'Touch Drawing Active (Tap to enable Stylus-Only / Palm Rejection)',
                    child: InkWell(
                      onTap: () => controller.toggleStylusOnly(),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        constraints: BoxConstraints(minHeight: minTouchTarget, minWidth: minTouchTarget),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: !state.allowFingerDrawing ? primaryColor.withOpacity(0.22) : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: !state.allowFingerDrawing ? primaryColor : outlineColor,
                            width: isOutdoor ? 1.5 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              !state.allowFingerDrawing ? Icons.draw_rounded : Icons.touch_app_rounded,
                              size: iconSize - 4,
                              color: !state.allowFingerDrawing ? primaryColor : textColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              !state.allowFingerDrawing ? 'Stylus Only' : 'Touch Ink',
                              style: TextStyle(
                                fontSize: isOutdoor ? 11 : 10,
                                fontWeight: FontWeight.bold,
                                color: !state.allowFingerDrawing ? primaryColor : textColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),

                  // Glove Mode Toggle
                  Tooltip(
                    message: isGlove ? 'Glove Mode Active (>= 56dp touch targets)' : 'Enable Glove Mode',
                    child: InkWell(
                      onTap: () {
                        ref.read(gloveModeProvider.notifier).toggleGloveMode();
                        controller.setGloveMode(!isGlove);
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        constraints: BoxConstraints(minHeight: minTouchTarget, minWidth: minTouchTarget),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: isGlove ? primaryColor.withOpacity(0.2) : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: isGlove ? primaryColor : outlineColor, width: isOutdoor ? 1.5 : 1.0),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.sports_handball_rounded, size: iconSize - 4, color: isGlove ? primaryColor : textColor),
                            const SizedBox(width: 4),
                            Text(
                              'Glove',
                              style: TextStyle(
                                fontSize: isOutdoor ? 11 : 10,
                                fontWeight: FontWeight.bold,
                                color: isGlove ? primaryColor : textColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),

                  // Wipe Lock Toggle
                  Tooltip(
                    message: state.isWipeLocked ? 'Canvas Frozen (Wipe Lock)' : 'Lock Canvas to Wipe Screen Dust',
                    child: IconButton(
                      icon: Icon(
                        state.isWipeLocked ? Icons.lock_rounded : Icons.lock_outline_rounded,
                        color: state.isWipeLocked ? primaryColor : textColor,
                        size: iconSize - 2,
                      ),
                      onPressed: () => controller.toggleWipeLock(),
                    ),
                  ),

                  // Undo / Redo
                  IconButton(
                    icon: Icon(Icons.undo_rounded, size: iconSize - 4),
                    color: state.canUndo ? textColor : textColor.withOpacity(0.3),
                    tooltip: 'Undo (reverts snap / stroke)',
                    onPressed: state.canUndo ? () => controller.undo() : null,
                  ),
                  IconButton(
                    icon: Icon(Icons.redo_rounded, size: iconSize - 4),
                    color: state.canRedo ? textColor : textColor.withOpacity(0.3),
                    tooltip: 'Redo',
                    onPressed: state.canRedo ? () => controller.redo() : null,
                  ),

                  // Sheet Navigation (multi-page drawings)
                  if (pageCount > 1) ...[
                    IconButton(
                      icon: Icon(Icons.chevron_left_rounded, size: iconSize - 2),
                      color: state.currentPage > 1 ? textColor : textColor.withOpacity(0.3),
                      tooltip: 'Previous Sheet',
                      onPressed: state.currentPage > 1
                          ? () => controller.setPage(state.currentPage - 1)
                          : null,
                    ),
                    Text(
                      '${state.currentPage}/$pageCount',
                      style: TextStyle(
                        fontSize: isOutdoor ? 12 : 11,
                        fontWeight: FontWeight.bold,
                        color: textColor,
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.chevron_right_rounded, size: iconSize - 2),
                      color: state.currentPage < pageCount ? textColor : textColor.withOpacity(0.3),
                      tooltip: 'Next Sheet',
                      onPressed: state.currentPage < pageCount
                          ? () => controller.setPage(state.currentPage + 1)
                          : null,
                    ),
                    const SizedBox(width: 4),
                  ],

                  // Zoom Controls (-  %  +)
                  if (onZoomOut != null)
                    IconButton(
                      icon: Icon(Icons.remove_rounded, size: iconSize - 4),
                      color: textColor,
                      tooltip: 'Zoom Out',
                      onPressed: onZoomOut,
                    ),
                  InkWell(
                    onTap: onResetZoom,
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      constraints: BoxConstraints(minHeight: minTouchTarget * 0.7),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: isOutdoor ? AppColors.outdoorChip : AppColors.lightChip,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: outlineColor, width: isOutdoor ? 1.5 : 1.0),
                      ),
                      child: Center(
                        child: Text(
                          '$zoomPct%',
                          style: TextStyle(
                            fontSize: isOutdoor ? 12 : 11,
                            fontWeight: FontWeight.bold,
                            color: primaryColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (onZoomIn != null)
                    IconButton(
                      icon: Icon(Icons.add_rounded, size: iconSize - 4),
                      color: textColor,
                      tooltip: 'Zoom In',
                      onPressed: onZoomIn,
                    ),
                  if (onRotateCanvas != null)
                    Tooltip(
                      message: 'Rotate Sheet 90° (${state.canvasQuarterTurns * 90}°)',
                      child: IconButton(
                        icon: Icon(
                          Icons.rotate_right_rounded,
                          size: iconSize - 2,
                          color: state.canvasQuarterTurns != 0 ? primaryColor : textColor,
                        ),
                        onPressed: onRotateCanvas,
                      ),
                    ),
                  if (onToggleFullscreen != null) ...[
                    const SizedBox(width: 2),
                    Tooltip(
                      message: state.isFullscreen ? 'Exit Full Canvas' : 'Full Canvas Mode',
                      child: IconButton(
                        icon: Icon(
                          state.isFullscreen
                              ? Icons.fullscreen_exit_rounded
                              : Icons.fullscreen_rounded,
                          size: iconSize - 2,
                          color: state.isFullscreen ? primaryColor : textColor,
                        ),
                        onPressed: onToggleFullscreen,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
