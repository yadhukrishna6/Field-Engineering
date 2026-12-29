import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';

@immutable
class FieldSession {
  final String id;
  final String? projectId;
  final String projectName;
  final String engineerName;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String notes;
  final List<String> drawingIds;
  final List<String> issueIds;
  final bool isActive;

  const FieldSession({
    required this.id,
    this.projectId,
    this.projectName = 'General Site Visit',
    required this.engineerName,
    required this.startedAt,
    this.endedAt,
    this.notes = '',
    this.drawingIds = const [],
    this.issueIds = const [],
    this.isActive = true,
  });

  FieldSession copyWith({
    DateTime? endedAt,
    String? notes,
    List<String>? drawingIds,
    List<String>? issueIds,
    bool? isActive,
  }) {
    return FieldSession(
      id: id,
      projectId: projectId,
      projectName: projectName,
      engineerName: engineerName,
      startedAt: startedAt,
      endedAt: endedAt ?? this.endedAt,
      notes: notes ?? this.notes,
      drawingIds: drawingIds ?? this.drawingIds,
      issueIds: issueIds ?? this.issueIds,
      isActive: isActive ?? this.isActive,
    );
  }

  /// Generates a formatted Markdown Field Session Report ready to copy/share.
  String toMarkdownReport({
    int openIssuesCount = 0,
    int totalDrawingsCount = 0,
  }) {
    final fmt = DateFormat('yyyy-MM-dd HH:mm');
    final buf = StringBuffer();
    buf.writeln('# FIELDDRAW — FIELD SESSION REPORT');
    buf.writeln('**Session ID:** `$id`');
    buf.writeln('**Project:** $projectName');
    buf.writeln('**Engineer:** $engineerName');
    buf.writeln('**Started:** ${fmt.format(startedAt)}');
    buf.writeln('**Ended:** ${endedAt != null ? fmt.format(endedAt!) : 'Active / In Progress'}');
    buf.writeln('**Drawings Touched:** ${drawingIds.length} (Library Total: $totalDrawingsCount)');
    buf.writeln('**Issues Logged/Tracked:** ${issueIds.length} (Open: $openIssuesCount)');
    if (notes.trim().isNotEmpty) {
      buf.writeln('\n## Inspection Notes');
      buf.writeln(notes.trim());
    }
    buf.writeln('\n---');
    buf.writeln('*All proposed redlines require engineering review & authorized sign-off before fabrication.*');
    return buf.toString();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        if (projectId != null) 'projectId': projectId,
        'projectName': projectName,
        'engineerName': engineerName,
        'startedAt': startedAt.toIso8601String(),
        if (endedAt != null) 'endedAt': endedAt!.toIso8601String(),
        'notes': notes,
        'drawingIds': drawingIds,
        'issueIds': issueIds,
        'isActive': isActive,
      };

  factory FieldSession.fromJson(Map<String, dynamic> json) {
    return FieldSession(
      id: json['id'] as String? ?? 'ses-${DateTime.now().microsecondsSinceEpoch}',
      projectId: json['projectId'] as String?,
      projectName: json['projectName'] as String? ?? 'General Site Visit',
      engineerName: json['engineerName'] as String? ?? 'Field Engineer',
      startedAt: DateTime.tryParse(json['startedAt'] as String? ?? '') ?? DateTime.now(),
      endedAt: DateTime.tryParse(json['endedAt'] as String? ?? ''),
      notes: json['notes'] as String? ?? '',
      drawingIds: (json['drawingIds'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      issueIds: (json['issueIds'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      isActive: json['isActive'] as bool? ?? false,
    );
  }
}

@immutable
class AuditLogEntry {
  final String id;
  final String drawingId;
  final String action;
  final String author;
  final String details;
  final DateTime timestamp;

  const AuditLogEntry({
    required this.id,
    required this.drawingId,
    required this.action,
    required this.author,
    required this.details,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'drawingId': drawingId,
        'action': action,
        'author': author,
        'details': details,
        'timestamp': timestamp.toIso8601String(),
      };

  factory AuditLogEntry.fromJson(Map<String, dynamic> json) {
    return AuditLogEntry(
      id: json['id'] as String? ?? 'aud-${DateTime.now().microsecondsSinceEpoch}',
      drawingId: json['drawingId'] as String? ?? '',
      action: json['action'] as String? ?? 'EDIT',
      author: json['author'] as String? ?? 'Field Engineer',
      details: json['details'] as String? ?? '',
      timestamp: DateTime.tryParse(json['timestamp'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

@immutable
class DrawingRevision {
  final String id;
  final String drawingId;
  final String revisionLabel;
  final String description;
  final String author;
  final String status; // draft | submittedForReview | approved | rejected | asBuilt | reopened
  final DateTime createdAt;

  const DrawingRevision({
    required this.id,
    required this.drawingId,
    required this.revisionLabel,
    this.description = '',
    required this.author,
    this.status = 'draft',
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'drawingId': drawingId,
        'revisionLabel': revisionLabel,
        'description': description,
        'author': author,
        'status': status,
        'createdAt': createdAt.toIso8601String(),
      };

  factory DrawingRevision.fromJson(Map<String, dynamic> json) {
    return DrawingRevision(
      id: json['id'] as String? ?? 'rev-${DateTime.now().microsecondsSinceEpoch}',
      drawingId: json['drawingId'] as String? ?? '',
      revisionLabel: json['revisionLabel'] as String? ?? 'REV 0',
      description: json['description'] as String? ?? '',
      author: json['author'] as String? ?? 'Field Engineer',
      status: json['status'] as String? ?? 'draft',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}
