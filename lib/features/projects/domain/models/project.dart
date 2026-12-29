import 'package:flutter/foundation.dart';

enum PackageOfflineStatus {
  notDownloaded('Online Only'),
  downloading('Downloading'),
  offlineReady('Offline Ready');

  final String label;
  const PackageOfflineStatus(this.label);

  static PackageOfflineStatus fromCode(String? code) {
    if (code == null) return PackageOfflineStatus.notDownloaded;
    return PackageOfflineStatus.values.firstWhere(
      (s) => s.name == code,
      orElse: () => PackageOfflineStatus.notDownloaded,
    );
  }
}

@immutable
class Project {
  final String id;
  final String jobNumber;
  final String name;
  final String area;
  final String description;
  final List<String> drawingIds;
  final PackageOfflineStatus offlineStatus;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Project({
    required this.id,
    required this.jobNumber,
    required this.name,
    this.area = '',
    this.description = '',
    this.drawingIds = const [],
    this.offlineStatus = PackageOfflineStatus.notDownloaded,
    required this.createdAt,
    required this.updatedAt,
  });

  Project copyWith({
    String? jobNumber,
    String? name,
    String? area,
    String? description,
    List<String>? drawingIds,
    PackageOfflineStatus? offlineStatus,
    DateTime? updatedAt,
  }) {
    return Project(
      id: id,
      jobNumber: jobNumber ?? this.jobNumber,
      name: name ?? this.name,
      area: area ?? this.area,
      description: description ?? this.description,
      drawingIds: drawingIds ?? this.drawingIds,
      offlineStatus: offlineStatus ?? this.offlineStatus,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'jobNumber': jobNumber,
        'name': name,
        'area': area,
        'description': description,
        'drawingIds': drawingIds,
        'offlineStatus': offlineStatus.name,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Project.fromJson(Map<String, dynamic> json) {
    return Project(
      id: json['id'] as String? ?? 'prj-${DateTime.now().microsecondsSinceEpoch}',
      jobNumber: json['jobNumber'] as String? ?? 'JOB-2026-001',
      name: json['name'] as String? ?? 'Untitled Project',
      area: json['area'] as String? ?? '',
      description: json['description'] as String? ?? '',
      drawingIds: (json['drawingIds'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      offlineStatus: PackageOfflineStatus.fromCode(json['offlineStatus'] as String?),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.now(),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}
