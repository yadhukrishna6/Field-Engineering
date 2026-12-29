import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/project_repository.dart';
import '../../domain/models/project.dart';

class ProjectsState {
  final List<Project> projects;
  final bool isLoading;
  final String searchQuery;

  const ProjectsState({
    this.projects = const [],
    this.isLoading = false,
    this.searchQuery = '',
  });

  List<Project> get filteredProjects {
    final q = searchQuery.trim().toLowerCase();
    if (q.isEmpty) return projects;
    return projects
        .where((p) =>
            p.name.toLowerCase().contains(q) ||
            p.jobNumber.toLowerCase().contains(q) ||
            p.area.toLowerCase().contains(q))
        .toList();
  }

  ProjectsState copyWith({
    List<Project>? projects,
    bool? isLoading,
    String? searchQuery,
  }) {
    return ProjectsState(
      projects: projects ?? this.projects,
      isLoading: isLoading ?? this.isLoading,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

class ProjectsController extends StateNotifier<ProjectsState> {
  final ProjectRepository _repository;

  ProjectsController(this._repository) : super(const ProjectsState()) {
    loadProjects();
  }

  Future<void> loadProjects() async {
    state = state.copyWith(isLoading: true);
    final list = await _repository.getAllProjects();
    if (!mounted) return;
    state = state.copyWith(projects: list, isLoading: false);
  }

  Future<Project> createProject({
    required String jobNumber,
    required String name,
    String area = '',
    String description = '',
    List<String> drawingIds = const [],
  }) async {
    final now = DateTime.now();
    final project = Project(
      id: 'prj-${now.microsecondsSinceEpoch}',
      jobNumber: jobNumber.trim().isEmpty ? 'JOB-2026-001' : jobNumber.trim(),
      name: name.trim(),
      area: area.trim(),
      description: description.trim(),
      drawingIds: drawingIds,
      offlineStatus: PackageOfflineStatus.notDownloaded,
      createdAt: now,
      updatedAt: now,
    );
    await _repository.saveProject(project);
    if (!mounted) return project;
    state = state.copyWith(projects: [project, ...state.projects]);
    return project;
  }

  Future<void> toggleDrawingInProject(String projectId, String drawingId) async {
    final idx = state.projects.indexWhere((p) => p.id == projectId);
    if (idx == -1) return;
    final p = state.projects[idx];
    final ids = List<String>.from(p.drawingIds);
    if (ids.contains(drawingId)) {
      ids.remove(drawingId);
    } else {
      ids.add(drawingId);
    }
    final updated = p.copyWith(drawingIds: ids, updatedAt: DateTime.now());
    await _repository.saveProject(updated);
    if (!mounted) return;
    final copy = List<Project>.from(state.projects);
    copy[idx] = updated;
    state = state.copyWith(projects: copy);
  }

  Future<void> markPackageOfflineReady(String projectId, bool offlineReady) async {
    final idx = state.projects.indexWhere((p) => p.id == projectId);
    if (idx == -1) return;
    final updated = state.projects[idx].copyWith(
      offlineStatus: offlineReady
          ? PackageOfflineStatus.offlineReady
          : PackageOfflineStatus.notDownloaded,
      updatedAt: DateTime.now(),
    );
    await _repository.saveProject(updated);
    if (!mounted) return;
    final copy = List<Project>.from(state.projects);
    copy[idx] = updated;
    state = state.copyWith(projects: copy);
  }

  Future<void> deleteProject(String id) async {
    await _repository.deleteProject(id);
    if (!mounted) return;
    state = state.copyWith(projects: state.projects.where((p) => p.id != id).toList());
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }
}

final projectsControllerProvider =
    StateNotifierProvider<ProjectsController, ProjectsState>((ref) {
  final repo = ref.watch(projectRepositoryProvider);
  return ProjectsController(repo);
});
