import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/models/annotation_item.dart';

class ShapesSelectionPopup extends StatelessWidget {
  final AnnotationType currentShape;
  final ValueChanged<AnnotationType> onSelectShape;
  final bool isOutdoor;
  final bool? isDarkOverride;

  const ShapesSelectionPopup({
    super.key,
    required this.currentShape,
    required this.onSelectShape,
    this.isOutdoor = false,
    this.isDarkOverride,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = isDarkOverride ?? (Theme.of(context).brightness == Brightness.dark);
    final surfaceColor = isOutdoor
        ? AppColors.outdoorSurface
        : (isDark ? AppColors.darkSurface : AppColors.lightSurface);
    final textColor = isOutdoor
        ? AppColors.outdoorText
        : (isDark ? AppColors.darkText : AppColors.lightText);
    final primaryColor = isOutdoor
        ? AppColors.outdoorPrimary
        : (isDark ? AppColors.darkPrimary : AppColors.lightPrimary);
    final outlineColor = isOutdoor
        ? AppColors.outdoorOutline
        : (isDark ? AppColors.darkOutline : AppColors.lightOutline);

    final shapes = [
      {'type': AnnotationType.line, 'label': 'Line', 'icon': Icons.horizontal_rule_rounded},
      {'type': AnnotationType.arrow, 'label': 'Arrow', 'icon': Icons.arrow_forward_rounded},
      {'type': AnnotationType.rectangle, 'label': 'Rectangle', 'icon': Icons.crop_square_rounded},
      {'type': AnnotationType.cloud, 'label': 'Revision Cloud', 'icon': Icons.cloud_outlined},
      {'type': AnnotationType.circle, 'label': 'Circle', 'icon': Icons.circle_outlined},
      {'type': AnnotationType.ellipse, 'label': 'Ellipse', 'icon': Icons.panorama_fish_eye_rounded},
    ];

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: outlineColor, width: isOutdoor ? 1.5 : 1.0),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: shapes.map((shape) {
          final type = shape['type'] as AnnotationType;
          final isSelected = currentShape == type;

          return InkWell(
            onTap: () {
              Navigator.pop(context);
              onSelectShape(type);
            },
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              margin: const EdgeInsets.symmetric(vertical: 2),
              decoration: BoxDecoration(
                color: isSelected ? primaryColor.withOpacity(0.18) : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(shape['icon'] as IconData, size: 18, color: isSelected ? primaryColor : textColor),
                  const SizedBox(width: 10),
                  Text(
                    shape['label'] as String,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                      color: isSelected ? primaryColor : textColor,
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}
