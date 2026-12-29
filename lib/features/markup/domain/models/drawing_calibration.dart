import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import '../utils/field_calculator.dart';
import 'point_2d.dart';

/// Supported engineering measurement display units for drawing dimensions.
enum MeasurementUnit {
  mm('mm', 'Millimetres'),
  m('m', 'Metres'),
  inch('in', 'Inches'),
  ft('ft', 'Feet'),
  ftIn('ft-in', 'Feet & Inches');

  final String symbol;
  final String displayName;

  const MeasurementUnit(this.symbol, this.displayName);

  /// Converts a value expressed in this unit to millimetres.
  double toMm(double value) {
    switch (this) {
      case MeasurementUnit.mm:
        return value;
      case MeasurementUnit.m:
        return FieldCalculator.metersToMm(value);
      case MeasurementUnit.inch:
        return FieldCalculator.inchesToMm(value);
      case MeasurementUnit.ft:
      case MeasurementUnit.ftIn:
        return FieldCalculator.feetToMm(value);
    }
  }

  /// Formats a millimetre distance in this unit with the requested precision.
  String formatFromMm(double mm, {int precision = 1}) {
    switch (this) {
      case MeasurementUnit.mm:
        return '${mm.toStringAsFixed(precision == 0 ? 0 : precision)} mm';
      case MeasurementUnit.m:
        return '${FieldCalculator.mmToMeters(mm).toStringAsFixed(math.max(2, precision))} m';
      case MeasurementUnit.inch:
        return '${FieldCalculator.mmToInches(mm).toStringAsFixed(precision)}"';
      case MeasurementUnit.ft:
        return '${FieldCalculator.mmToFeet(mm).toStringAsFixed(math.max(2, precision))} ft';
      case MeasurementUnit.ftIn:
        return FieldCalculator.formatFeetInches(mm);
    }
  }

  static MeasurementUnit fromCode(String? code) {
    if (code == null) return MeasurementUnit.mm;
    return MeasurementUnit.values.firstWhere(
      (u) => u.name == code || u.symbol == code,
      orElse: () => MeasurementUnit.mm,
    );
  }
}

/// Two-point scale calibration stored per drawing and sheet.
@immutable
class DrawingCalibration {
  final String drawingId;
  final int pageNumber;
  final Point2D pointA;
  final Point2D pointB;
  final double realDistanceMm;
  final double aspectRatio; // width / height of the drawing canvas (A3 = 1.414)
  final bool isRasterWarning;
  final DateTime calibratedAt;
  final String calibratedBy;

  const DrawingCalibration({
    required this.drawingId,
    required this.pageNumber,
    required this.pointA,
    required this.pointB,
    required this.realDistanceMm,
    this.aspectRatio = 1.414,
    this.isRasterWarning = false,
    required this.calibratedAt,
    this.calibratedBy = 'Field Engineer',
  });

  /// Computes aspect-corrected normalized Euclidean distance between two points.
  static double normalizedDistance(
    Point2D a,
    Point2D b, {
    double aspectRatio = 1.414,
  }) {
    final dx = (b.x - a.x) * aspectRatio;
    final dy = b.y - a.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  double get referenceNormalizedLength =>
      normalizedDistance(pointA, pointB, aspectRatio: aspectRatio);

  /// Millimetres per aspect-corrected normalized unit.
  double get mmPerUnit {
    final refLen = referenceNormalizedLength;
    if (refLen <= 1e-6 || realDistanceMm <= 0) return 0.0;
    return realDistanceMm / refLen;
  }

  bool get isValid => mmPerUnit > 0.0;

  /// Measures real-world approximate distance in mm between [p1] and [p2].
  double measureDistanceMm(Point2D p1, Point2D p2) {
    if (!isValid) return 0.0;
    return normalizedDistance(p1, p2, aspectRatio: aspectRatio) * mmPerUnit;
  }

  Map<String, dynamic> toJson() => {
        'drawingId': drawingId,
        'pageNumber': pageNumber,
        'pointA': pointA.toJson(),
        'pointB': pointB.toJson(),
        'realDistanceMm': realDistanceMm,
        'aspectRatio': aspectRatio,
        'isRasterWarning': isRasterWarning,
        'calibratedAt': calibratedAt.toIso8601String(),
        'calibratedBy': calibratedBy,
      };

  factory DrawingCalibration.fromJson(Map<String, dynamic> json) {
    return DrawingCalibration(
      drawingId: json['drawingId'] as String? ?? '',
      pageNumber: (json['pageNumber'] as num?)?.toInt() ?? 1,
      pointA: Point2D.fromJson(json['pointA'] as Map<String, dynamic>),
      pointB: Point2D.fromJson(json['pointB'] as Map<String, dynamic>),
      realDistanceMm: (json['realDistanceMm'] as num?)?.toDouble() ?? 0.0,
      aspectRatio: (json['aspectRatio'] as num?)?.toDouble() ?? 1.414,
      isRasterWarning: json['isRasterWarning'] as bool? ?? false,
      calibratedAt: DateTime.tryParse(json['calibratedAt'] as String? ?? '') ??
          DateTime.now(),
      calibratedBy: json['calibratedBy'] as String? ?? 'Field Engineer',
    );
  }
}
