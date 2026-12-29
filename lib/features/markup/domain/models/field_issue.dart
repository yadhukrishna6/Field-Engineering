import 'package:flutter/material.dart';
import 'annotation_item.dart';

enum FieldIssueStatus {
  open('Open', Color(0xFFD03A33)),
  inProgress('In Progress', Color(0xFFE06A26)),
  pendingVerification('Pending Verification', Color(0xFF185FA5)),
  verified('Verified', Color(0xFF2E7D32)),
  closed('Closed', Color(0xFF5F6F75));

  final String label;
  final Color color;

  const FieldIssueStatus(this.label, this.color);

  static FieldIssueStatus fromCode(String? code) {
    if (code == null) return FieldIssueStatus.open;
    return FieldIssueStatus.values.firstWhere(
      (s) => s.name == code || s.label.toLowerCase() == code.toLowerCase(),
      orElse: () => FieldIssueStatus.open,
    );
  }
}

enum FieldIssuePriority {
  low('Low', Color(0xFF5F6F75)),
  medium('Medium', Color(0xFF185FA5)),
  high('High', Color(0xFFE06A26)),
  critical('Critical', Color(0xFFC62828));

  final String label;
  final Color color;

  const FieldIssuePriority(this.label, this.color);

  static FieldIssuePriority fromCode(String? code) {
    if (code == null) return FieldIssuePriority.medium;
    return FieldIssuePriority.values.firstWhere(
      (p) => p.name == code || p.label.toLowerCase() == code.toLowerCase(),
      orElse: () => FieldIssuePriority.medium,
    );
  }
}

@immutable
class FieldIssue {
  final String id;
  final String issueNumber; // e.g., ISS-001
  final String drawingId;
  final String drawingName;
  final int pageNumber;
  final double? x;
  final double? y;
  final String title;
  final String description;
  final FieldIssueStatus status;
  final FieldIssuePriority priority;
  final String assignedEngineer;
  final String? calloutRef; // e.g., #001
  final GpsCoord? gps;
  final String? locationDescription;
  final String? photoBase64;
  final DateTime createdAt;
  final DateTime updatedAt;

  const FieldIssue({
    required this.id,
    required this.issueNumber,
    required this.drawingId,
    required this.drawingName,
    this.pageNumber = 1,
    this.x,
    this.y,
    required this.title,
    this.description = '',
    this.status = FieldIssueStatus.open,
    this.priority = FieldIssuePriority.medium,
    this.assignedEngineer = 'Unassigned',
    this.calloutRef,
    this.gps,
    this.locationDescription,
    this.photoBase64,
    required this.createdAt,
    required this.updatedAt,
  });

  FieldIssue copyWith({
    String? title,
    String? description,
    FieldIssueStatus? status,
    FieldIssuePriority? priority,
    String? assignedEngineer,
    String? calloutRef,
    GpsCoord? gps,
    String? locationDescription,
    String? photoBase64,
    DateTime? updatedAt,
  }) {
    return FieldIssue(
      id: id,
      issueNumber: issueNumber,
      drawingId: drawingId,
      drawingName: drawingName,
      pageNumber: pageNumber,
      x: x,
      y: y,
      title: title ?? this.title,
      description: description ?? this.description,
      status: status ?? this.status,
      priority: priority ?? this.priority,
      assignedEngineer: assignedEngineer ?? this.assignedEngineer,
      calloutRef: calloutRef ?? this.calloutRef,
      gps: gps ?? this.gps,
      locationDescription: locationDescription ?? this.locationDescription,
      photoBase64: photoBase64 ?? this.photoBase64,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'issueNumber': issueNumber,
        'drawingId': drawingId,
        'drawingName': drawingName,
        'pageNumber': pageNumber,
        if (x != null) 'x': x,
        if (y != null) 'y': y,
        'title': title,
        'description': description,
        'status': status.name,
        'priority': priority.name,
        'assignedEngineer': assignedEngineer,
        if (calloutRef != null) 'calloutRef': calloutRef,
        if (gps != null) 'gps': gps!.toJson(),
        if (locationDescription != null)
          'locationDescription': locationDescription,
        if (photoBase64 != null) 'photoBase64': photoBase64,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory FieldIssue.fromJson(Map<String, dynamic> json) {
    return FieldIssue(
      id: json['id'] as String? ?? 'iss-${DateTime.now().microsecondsSinceEpoch}',
      issueNumber: json['issueNumber'] as String? ?? 'ISS-001',
      drawingId: json['drawingId'] as String? ?? '',
      drawingName: json['drawingName'] as String? ?? 'Drawing',
      pageNumber: (json['pageNumber'] as num?)?.toInt() ?? 1,
      x: (json['x'] as num?)?.toDouble(),
      y: (json['y'] as num?)?.toDouble(),
      title: json['title'] as String? ?? 'Field Issue',
      description: json['description'] as String? ?? '',
      status: FieldIssueStatus.fromCode(json['status'] as String?),
      priority: FieldIssuePriority.fromCode(json['priority'] as String?),
      assignedEngineer: json['assignedEngineer'] as String? ?? 'Unassigned',
      calloutRef: json['calloutRef'] as String?,
      gps: json['gps'] != null
          ? GpsCoord.fromJson(json['gps'] as Map<String, dynamic>)
          : null,
      locationDescription: json['locationDescription'] as String?,
      photoBase64: json['photoBase64'] as String?,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      updatedAt:
          DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}
