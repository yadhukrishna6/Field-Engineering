import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/models/drawing_calibration.dart';
import '../../domain/utils/field_calculator.dart';

class CalibrationInputResult {
  final double realDistanceMm;
  final MeasurementUnit unit;

  const CalibrationInputResult({
    required this.realDistanceMm,
    required this.unit,
  });
}

/// Dialog prompting the engineer to enter the real-world distance between
/// two picked reference points on the drawing.
class CalibrationDialog extends StatefulWidget {
  final MeasurementUnit initialUnit;
  final bool isRasterDrawing;
  final bool isOutdoor;
  final bool isDark;

  const CalibrationDialog({
    super.key,
    required this.initialUnit,
    required this.isRasterDrawing,
    required this.isOutdoor,
    required this.isDark,
  });

  static Future<CalibrationInputResult?> show(
    BuildContext context, {
    required MeasurementUnit initialUnit,
    required bool isRasterDrawing,
    required bool isOutdoor,
    required bool isDark,
  }) {
    return showDialog<CalibrationInputResult>(
      context: context,
      builder: (ctx) => CalibrationDialog(
        initialUnit: initialUnit,
        isRasterDrawing: isRasterDrawing,
        isOutdoor: isOutdoor,
        isDark: isDark,
      ),
    );
  }

  @override
  State<CalibrationDialog> createState() => _CalibrationDialogState();
}

class _CalibrationDialogState extends State<CalibrationDialog> {
  final TextEditingController _valueCtrl = TextEditingController(text: '500');
  late MeasurementUnit _selectedUnit;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedUnit = widget.initialUnit == MeasurementUnit.ftIn
        ? MeasurementUnit.ft
        : widget.initialUnit;
  }

  @override
  void dispose() {
    _valueCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final parsed = double.tryParse(_valueCtrl.text.trim());
    if (parsed == null || parsed <= 0) {
      setState(() => _error = 'Enter a positive numeric distance.');
      return;
    }
    Navigator.of(context).pop(
      CalibrationInputResult(
        realDistanceMm: _selectedUnit.toMm(parsed),
        unit: _selectedUnit,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = widget.isOutdoor
        ? AppColors.outdoorPrimary
        : (widget.isDark ? AppColors.darkPrimary : AppColors.lightPrimary);

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.straighten_rounded, color: primaryColor),
          const SizedBox(width: 8),
          const Expanded(child: Text('Calibrate Drawing Scale')),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Enter the known real-world distance between the two reference points you selected.',
              style: TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _valueCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: 'Known distance',
                      border: const OutlineInputBorder(),
                      errorText: _error,
                    ),
                    onSubmitted: (_) => _submit(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<MeasurementUnit>(
                    value: _selectedUnit,
                    decoration: const InputDecoration(
                      labelText: 'Unit',
                      border: OutlineInputBorder(),
                    ),
                    items: MeasurementUnit.values
                        .where((u) => u != MeasurementUnit.ftIn)
                        .map((u) => DropdownMenuItem(value: u, child: Text(u.symbol)))
                        .toList(),
                    onChanged: (u) {
                      if (u != null) setState(() => _selectedUnit = u);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (widget.isRasterDrawing)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3E0),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFFFB74D)),
                ),
                child: const Text(
                  'Warning: Raster / scanned image drawings may have skew or lens distortion. Measurements are approximate.',
                  style: TextStyle(fontSize: 11, color: Color(0xFFE65100), fontWeight: FontWeight.w600),
                ),
              ),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.blueGrey.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                FieldCalculator.disclaimer,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
          onPressed: _submit,
          child: const Text('Apply Calibration'),
        ),
      ],
    );
  }
}
