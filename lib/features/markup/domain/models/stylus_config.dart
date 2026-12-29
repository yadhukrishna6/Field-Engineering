import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

/// Response curves for active stylus pressure sensitivity.
enum PressureCurve {
  soft('Soft', 'Easier light strokes (gloved / light hand)'),
  linear('Linear', '1:1 hardware pressure response'),
  firm('Firm', 'Requires firmer press for thick lines');

  final String label;
  final String description;

  const PressureCurve(this.label, this.description);

  /// Maps normalized raw pressure [0.0..1.0] through the curve.
  double apply(double raw) {
    final clamped = raw.clamp(0.0, 1.0);
    switch (this) {
      case PressureCurve.soft:
        return math.pow(clamped, 0.65).toDouble();
      case PressureCurve.linear:
        return clamped;
      case PressureCurve.firm:
        return math.pow(clamped, 1.55).toDouble();
    }
  }

  /// Computes effective stroke width from base width and raw pressure [0.0..1.0].
  /// Range scales smoothly from 0.45x (very light) to 1.65x (firm).
  double modulateWidth(double baseWidth, double rawPressure) {
    final curved = apply(rawPressure);
    final factor = 0.45 + (curved * 1.2);
    return (baseWidth * factor).clamp(0.8, 22.0);
  }
}

/// Active stylus hardware capabilities and user preferences.
@immutable
class StylusConfig {
  final bool pressureSensitivityEnabled;
  final PressureCurve pressureCurve;
  final bool stylusButtonAsEraser;
  final bool stylusHardwareDetected;
  final bool variablePressureDetected;
  final double lastRawPressure;

  const StylusConfig({
    this.pressureSensitivityEnabled = true,
    this.pressureCurve = PressureCurve.linear,
    this.stylusButtonAsEraser = true,
    this.stylusHardwareDetected = false,
    this.variablePressureDetected = false,
    this.lastRawPressure = 0.5,
  });

  /// Normalizes a Flutter [PointerEvent]'s pressure to [0.0..1.0].
  /// Returns null when the device does not report meaningful pressure.
  static double? normalizePressure(PointerEvent event) {
    if (event.kind != PointerDeviceKind.stylus &&
        event.kind != PointerDeviceKind.invertedStylus) {
      return null;
    }
    final minP = event.pressureMin;
    final maxP = event.pressureMax;
    final span = maxP - minP;
    if (span <= 0.0) return null;
    final normalized = ((event.pressure - minP) / span).clamp(0.0, 1.0);
    return normalized;
  }

  /// Returns true when the event looks like a real variable-pressure reading
  /// (as opposed to rugged tablets reporting a fixed constant 0.0 or 1.0).
  static bool isVariablePressureSample(double? normalizedPressure) {
    if (normalizedPressure == null) return false;
    return normalizedPressure > 0.02 && normalizedPressure < 0.98;
  }

  /// Returns true if the event is the hardware eraser end or eraser side button.
  static bool isEraserStylusEvent(PointerEvent event, {required bool buttonAsEraser}) {
    if (event.kind == PointerDeviceKind.invertedStylus) return true;
    if (buttonAsEraser &&
        event.kind == PointerDeviceKind.stylus &&
        (event.buttons & kSecondaryStylusButton != 0)) {
      return true;
    }
    return false;
  }

  StylusConfig copyWith({
    bool? pressureSensitivityEnabled,
    PressureCurve? pressureCurve,
    bool? stylusButtonAsEraser,
    bool? stylusHardwareDetected,
    bool? variablePressureDetected,
    double? lastRawPressure,
  }) {
    return StylusConfig(
      pressureSensitivityEnabled:
          pressureSensitivityEnabled ?? this.pressureSensitivityEnabled,
      pressureCurve: pressureCurve ?? this.pressureCurve,
      stylusButtonAsEraser: stylusButtonAsEraser ?? this.stylusButtonAsEraser,
      stylusHardwareDetected:
          stylusHardwareDetected ?? this.stylusHardwareDetected,
      variablePressureDetected:
          variablePressureDetected ?? this.variablePressureDetected,
      lastRawPressure: lastRawPressure ?? this.lastRawPressure,
    );
  }
}
