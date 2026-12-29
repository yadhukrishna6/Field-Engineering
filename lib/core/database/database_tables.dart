class DatabaseTables {
  static const String drawings = 'drawings';
  static const String pageMarkups = 'page_markups';
  static const String drawingCalibrations = 'drawing_calibrations';
  static const String fieldIssues = 'field_issues';
  static const String projects = 'projects';
  static const String fieldSessions = 'field_sessions';
  static const String auditLogs = 'audit_logs';
  static const String drawingRevisions = 'drawing_revisions';

  // Common Columns
  static const String colId = 'id';
  static const String colName = 'name';
  static const String colFileType = 'fileType';
  static const String colPageCount = 'pageCount';
  static const String colLocalPath = 'localPath';
  static const String colFileUrl = 'fileUrl';
  static const String colCreatedAt = 'createdAt';

  // Page Markup & Calibration Columns
  static const String colDrawingId = 'drawingId';
  static const String colPageNumber = 'pageNumber';
  static const String colPayload = 'payload';
  static const String colVersion = 'version';
  static const String colUpdatedAt = 'updatedAt';

  // Field Issue Columns
  static const String colIssueNumber = 'issueNumber';
  static const String colStatus = 'status';
  static const String colPriority = 'priority';
}
