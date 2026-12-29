import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/repositories/field_issue_repository.dart';
import '../../domain/models/annotation_item.dart';
import '../../domain/models/field_issue.dart';

class FieldIssuesState {
  final List<FieldIssue> issues;
  final bool isLoading;
  final String searchQuery;
  final FieldIssueStatus? statusFilter;
  final String? drawingIdFilter;

  const FieldIssuesState({
    this.issues = const [],
    this.isLoading = false,
    this.searchQuery = '',
    this.statusFilter,
    this.drawingIdFilter,
  });

  List<FieldIssue> get filteredIssues {
    final q = searchQuery.trim().toLowerCase();
    return issues.where((issue) {
      if (drawingIdFilter != null && issue.drawingId != drawingIdFilter) {
        return false;
      }
      if (statusFilter != null && issue.status != statusFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return issue.issueNumber.toLowerCase().contains(q) ||
          issue.title.toLowerCase().contains(q) ||
          issue.description.toLowerCase().contains(q) ||
          issue.drawingName.toLowerCase().contains(q) ||
          issue.assignedEngineer.toLowerCase().contains(q) ||
          (issue.calloutRef?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  int get openCount =>
      issues.where((i) => i.status != FieldIssueStatus.closed && i.status != FieldIssueStatus.verified).length;

  FieldIssuesState copyWith({
    List<FieldIssue>? issues,
    bool? isLoading,
    String? searchQuery,
    FieldIssueStatus? statusFilter,
    bool clearStatusFilter = false,
    String? drawingIdFilter,
    bool clearDrawingIdFilter = false,
  }) {
    return FieldIssuesState(
      issues: issues ?? this.issues,
      isLoading: isLoading ?? this.isLoading,
      searchQuery: searchQuery ?? this.searchQuery,
      statusFilter: clearStatusFilter ? null : (statusFilter ?? this.statusFilter),
      drawingIdFilter: clearDrawingIdFilter ? null : (drawingIdFilter ?? this.drawingIdFilter),
    );
  }
}

class FieldIssuesController extends StateNotifier<FieldIssuesState> {
  final FieldIssueRepository _repository;

  FieldIssuesController(this._repository) : super(const FieldIssuesState()) {
    loadIssues();
  }

  Future<void> loadIssues() async {
    state = state.copyWith(isLoading: true);
    final items = await _repository.getAllIssues();
    if (!mounted) return;
    state = state.copyWith(issues: items, isLoading: false);
  }

  String _nextIssueNumber() {
    int maxNum = 0;
    for (final issue in state.issues) {
      final match = RegExp(r'(\d+)$').firstMatch(issue.issueNumber);
      if (match != null) {
        final n = int.tryParse(match.group(1)!) ?? 0;
        if (n > maxNum) maxNum = n;
      }
    }
    return 'ISS-${(maxNum + 1).toString().padLeft(3, '0')}';
  }

  Future<FieldIssue> createIssue({
    required String drawingId,
    required String drawingName,
    int pageNumber = 1,
    double? x,
    double? y,
    required String title,
    String description = '',
    FieldIssuePriority priority = FieldIssuePriority.medium,
    String assignedEngineer = 'Field Engineer',
    String? calloutRef,
    GpsCoord? gps,
    String? locationDescription,
    String? photoBase64,
  }) async {
    final now = DateTime.now();
    final issue = FieldIssue(
      id: 'iss-${now.microsecondsSinceEpoch}',
      issueNumber: _nextIssueNumber(),
      drawingId: drawingId,
      drawingName: drawingName,
      pageNumber: pageNumber,
      x: x,
      y: y,
      title: title.trim(),
      description: description.trim(),
      status: FieldIssueStatus.open,
      priority: priority,
      assignedEngineer: assignedEngineer.trim().isEmpty ? 'Unassigned' : assignedEngineer.trim(),
      calloutRef: calloutRef,
      gps: gps,
      locationDescription: locationDescription,
      photoBase64: photoBase64,
      createdAt: now,
      updatedAt: now,
    );
    await _repository.saveIssue(issue);
    if (!mounted) return issue;
    state = state.copyWith(issues: [issue, ...state.issues]);
    return issue;
  }

  Future<void> updateIssueStatus(String id, FieldIssueStatus status) async {
    final idx = state.issues.indexWhere((i) => i.id == id);
    if (idx == -1) return;
    final updated = state.issues[idx].copyWith(status: status, updatedAt: DateTime.now());
    await _repository.saveIssue(updated);
    if (!mounted) return;
    final list = List<FieldIssue>.from(state.issues);
    list[idx] = updated;
    state = state.copyWith(issues: list);
  }

  Future<void> updateIssue(FieldIssue updatedIssue) async {
    final idx = state.issues.indexWhere((i) => i.id == updatedIssue.id);
    if (idx == -1) return;
    await _repository.saveIssue(updatedIssue);
    if (!mounted) return;
    final list = List<FieldIssue>.from(state.issues);
    list[idx] = updatedIssue;
    state = state.copyWith(issues: list);
  }

  Future<void> deleteIssue(String id) async {
    await _repository.deleteIssue(id);
    if (!mounted) return;
    state = state.copyWith(issues: state.issues.where((i) => i.id != id).toList());
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setStatusFilter(FieldIssueStatus? status) {
    state = state.copyWith(
      statusFilter: status,
      clearStatusFilter: status == null,
    );
  }

  void setDrawingIdFilter(String? drawingId) {
    state = state.copyWith(
      drawingIdFilter: drawingId,
      clearDrawingIdFilter: drawingId == null,
    );
  }
}

final fieldIssuesControllerProvider =
    StateNotifierProvider<FieldIssuesController, FieldIssuesState>((ref) {
  final repo = ref.watch(fieldIssueRepositoryProvider);
  return FieldIssuesController(repo);
});
