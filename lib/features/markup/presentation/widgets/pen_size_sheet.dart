import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

class PenSizePreset {
  final String label;
  final double width;

  const PenSizePreset({
    required this.label,
    required this.width,
  });
}

/// Bottom sheet for selecting and previewing pen stroke width with explicit px labels.
class PenSizeSheet extends StatefulWidget {
  final double initialWidth;
  final Color activeColor;
  final bool isGloveMode;
  final bool isDark;
  final bool isOutdoor;
  final ValueChanged<double> onWidthChanged;

  static const double minWidth = 1.0;
  static const double maxWidth = 12.0;
  static const double gloveMinWidth = 4.0;

  static const List<PenSizePreset> presets = [
    PenSizePreset(label: 'Fine', width: 1.5),
    PenSizePreset(label: 'Thin', width: 2.0),
    PenSizePreset(label: 'Medium', width: 4.0),
    PenSizePreset(label: 'Thick', width: 8.0),
    PenSizePreset(label: 'Heavy', width: 12.0),
  ];

  const PenSizeSheet({
    super.key,
    required this.initialWidth,
    required this.activeColor,
    required this.isGloveMode,
    required this.isDark,
    required this.isOutdoor,
    required this.onWidthChanged,
  });

  static String formatSize(double width) {
    final rounded = (width * 2).round() / 2.0;
    return rounded == rounded.roundToDouble()
        ? '${rounded.toInt()}px'
        : '${rounded.toStringAsFixed(1)}px';
  }

  static String labelForSize(double width) {
    if (width <= 1.5) return 'Fine';
    if (width <= 2.5) return 'Thin';
    if (width <= 5.0) return 'Medium';
    if (width <= 9.0) return 'Thick';
    return 'Heavy';
  }

  static Future<void> show(
    BuildContext context, {
    required double initialWidth,
    required Color activeColor,
    required bool isGloveMode,
    required bool isDark,
    required bool isOutdoor,
    required ValueChanged<double> onWidthChanged,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => PenSizeSheet(
        initialWidth: initialWidth,
        activeColor: activeColor,
        isGloveMode: isGloveMode,
        isDark: isDark,
        isOutdoor: isOutdoor,
        onWidthChanged: onWidthChanged,
      ),
    );
  }

  @override
  State<PenSizeSheet> createState() => _PenSizeSheetState();
}

class _PenSizeSheetState extends State<PenSizeSheet> {
  late double _currentWidth;

  double get _effectiveMin =>
      widget.isGloveMode ? PenSizeSheet.gloveMinWidth : PenSizeSheet.minWidth;

  @override
  void initState() {
    super.initState();
    _currentWidth = widget.initialWidth.clamp(_effectiveMin, PenSizeSheet.maxWidth).toDouble();
  }

  void _updateWidth(double value) {
    final clamped = value.clamp(_effectiveMin, PenSizeSheet.maxWidth).toDouble();
    final snapped = (clamped * 2).round() / 2.0;
    setState(() {
      _currentWidth = snapped;
    });
    widget.onWidthChanged(snapped);
  }

  @override
  Widget build(BuildContext context) {
    final surfaceColor = widget.isOutdoor
        ? AppColors.outdoorSurface
        : (widget.isDark ? AppColors.darkSurface : AppColors.lightSurface);
    final outlineColor = widget.isOutdoor
        ? AppColors.outdoorOutline
        : (widget.isDark ? AppColors.darkOutline : AppColors.lightOutline);
    final textColor = widget.isOutdoor
        ? AppColors.outdoorText
        : (widget.isDark ? AppColors.darkText : AppColors.lightText);
    final secondaryTextColor = widget.isOutdoor
        ? AppColors.outdoorSecondaryText
        : (widget.isDark ? AppColors.darkSecondaryText : AppColors.lightSecondaryText);
    final primaryColor = widget.isOutdoor
        ? AppColors.outdoorPrimary
        : (widget.isDark ? AppColors.darkPrimary : AppColors.lightPrimary);

    final sizeText = PenSizeSheet.formatSize(_currentWidth);
    final sizeLabel = PenSizeSheet.labelForSize(_currentWidth);
    final divisions = ((PenSizeSheet.maxWidth - _effectiveMin) * 2).round();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
            border: widget.isOutdoor
                ? Border(top: BorderSide(color: outlineColor, width: 2.0))
                : null,
            boxShadow: const [
              BoxShadow(color: Colors.black26, blurRadius: 16, offset: Offset(0, -4)),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Drag handle
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: secondaryTextColor.withOpacity(0.35),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: primaryColor.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.line_weight_rounded, color: primaryColor, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pen Size',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: textColor,
                            ),
                          ),
                          Text(
                            'Stroke thickness for Pen, Marker, Highlighter & Shapes',
                            style: TextStyle(
                              fontSize: 12,
                              color: secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: primaryColor.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: primaryColor.withOpacity(0.5)),
                      ),
                      child: Text(
                        '$sizeText · $sizeLabel',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: primaryColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Live preview on white blueprint paper
                Container(
                  height: 60,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: AppColors.canvasPaper,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: outlineColor, width: widget.isOutdoor ? 1.5 : 1.0),
                  ),
                  child: CustomPaint(
                    painter: _StrokePreviewPainter(
                      color: widget.activeColor,
                      strokeWidth: _currentWidth,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Preset Chips
                Row(
                  children: PenSizeSheet.presets.map((preset) {
                    final isDisabled = widget.isGloveMode && preset.width < PenSizeSheet.gloveMinWidth;
                    final isSelected = (_currentWidth - preset.width).abs() < 0.01;
                    final previewDot = (preset.width * 1.4).clamp(4.0, 18.0);

                    return Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: InkWell(
                          onTap: isDisabled ? null : () => _updateWidth(preset.width),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            constraints: BoxConstraints(minHeight: widget.isGloveMode ? 64 : 58),
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? primaryColor.withOpacity(0.16)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected
                                    ? primaryColor
                                    : outlineColor.withOpacity(isDisabled ? 0.35 : 0.8),
                                width: isSelected ? 2.0 : (widget.isOutdoor ? 1.5 : 1.0),
                              ),
                            ),
                            child: Opacity(
                              opacity: isDisabled ? 0.4 : 1.0,
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    height: 20,
                                    child: Center(
                                      child: Container(
                                        width: previewDot,
                                        height: previewDot,
                                        decoration: BoxDecoration(
                                          color: isSelected ? widget.activeColor : textColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    preset.label,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isSelected ? primaryColor : textColor,
                                    ),
                                  ),
                                  Text(
                                    PenSizeSheet.formatSize(preset.width),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: isSelected ? primaryColor : secondaryTextColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),

                // Fine adjustment slider
                Row(
                  children: [
                    Text(
                      PenSizeSheet.formatSize(_effectiveMin),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: secondaryTextColor,
                      ),
                    ),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: widget.isOutdoor ? 5 : 4,
                          thumbShape: RoundSliderThumbShape(
                            enabledThumbRadius: widget.isGloveMode ? 12 : 9,
                          ),
                          overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
                          activeTrackColor: primaryColor,
                          inactiveTrackColor: outlineColor.withOpacity(0.5),
                          thumbColor: primaryColor,
                        ),
                        child: Slider(
                          value: _currentWidth,
                          min: _effectiveMin,
                          max: PenSizeSheet.maxWidth,
                          divisions: divisions > 0 ? divisions : null,
                          label: sizeText,
                          onChanged: _updateWidth,
                        ),
                      ),
                    ),
                    Text(
                      PenSizeSheet.formatSize(PenSizeSheet.maxWidth),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: secondaryTextColor,
                      ),
                    ),
                  ],
                ),

                if (widget.isGloveMode) ...[
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.info_outline_rounded, size: 15, color: primaryColor),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Glove Mode enforces a minimum pen size of 4px.',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: primaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StrokePreviewPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const _StrokePreviewPainter({
    required this.color,
    required this.strokeWidth,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final midY = size.height / 2;
    final path = Path()
      ..moveTo(0, midY)
      ..cubicTo(
        size.width * 0.28,
        midY - 22,
        size.width * 0.72,
        midY + 22,
        size.width,
        midY,
      );

    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _StrokePreviewPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
  }
}
