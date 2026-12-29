import 'package:flutter/material.dart';

/// Full engineering document approval lifecycle.
enum DrawingApprovalStatus {
  draft('Draft', Color(0xFF5F6F75), isReadOnly: false),
  submittedForReview('Submitted for Review', Color(0xFF185FA5), isReadOnly: true),
  approved('Approved', Color(0xFF2E7D32), isReadOnly: true),
  rejected('Rejected', Color(0xFFD03A33), isReadOnly: false),
  asBuilt('As-Built', Color(0xFF08605B), isReadOnly: true),
  reopened('Reopened', Color(0xFFE06A26), isReadOnly: false);

  final String label;
  final Color color;
  final bool isReadOnly;

  const DrawingApprovalStatus(
    this.label,
    this.color, {
    required this.isReadOnly,
  });

  static DrawingApprovalStatus fromCode(String? code) {
    if (code == null) return DrawingApprovalStatus.draft;
    return DrawingApprovalStatus.values.firstWhere(
      (s) => s.name == code || s.label.toLowerCase() == code.toLowerCase(),
      orElse: () => DrawingApprovalStatus.draft,
    );
  }
}

/// Role-based access control levels for controlled stamps & approvals.
enum UserRole {
  fieldEngineer(
    'Field Engineer',
    canApplyControlledSeals: false,
    canApproveOrReopen: false,
  ),
  reviewer(
    'Reviewer / QA-QC',
    canApplyControlledSeals: true,
    canApproveOrReopen: false,
  ),
  adminPe(
    'Admin / Licensed PE',
    canApplyControlledSeals: true,
    canApproveOrReopen: true,
  );

  final String displayName;
  final bool canApplyControlledSeals;
  final bool canApproveOrReopen;

  const UserRole(
    this.displayName, {
    required this.canApplyControlledSeals,
    required this.canApproveOrReopen,
  });

  /// Returns true when a stamp code represents a controlled seal requiring authorization.
  static bool isControlledSeal(String? sealCode) {
    if (sealCode == null) return false;
    return sealCode == 'qaQcSeal' ||
        sealCode == 'peSeal' ||
        sealCode == 'safetySeal' ||
        sealCode == 'signature';
  }
}
