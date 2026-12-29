import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_controller.dart';
import '../../../markup/presentation/controllers/drawings_list_controller.dart';
import '../../domain/models/project.dart';
import '../controllers/projects_controller.dart';

class ProjectsScreen extends ConsumerWidget {
  const ProjectsScreen({super.key});

  Future<void> _showCreateProjectDialog(BuildContext context, WidgetRef ref) async {
    final jobCtrl = TextEditingController(text: 'JOB-2026-');
    final nameCtrl = TextEditingController();
    final areaCtrl = TextEditingController();
    final descCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Engineering Project'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: jobCtrl,
                decoration: const InputDecoration(
                  labelText: 'Job number',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Project name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: areaCtrl,
                decoration: const InputDecoration(
                  labelText: 'Project area / unit',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Description / package notes',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (nameCtrl.text.trim().isEmpty) return;
              Navigator.of(ctx).pop(true);
            },
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (ok == true) {
      await ref.read(projectsControllerProvider.notifier).createProject(
            jobNumber: jobCtrl.text,
            name: nameCtrl.text,
            area: areaCtrl.text,
            description: descCtrl.text,
          );
    }

    jobCtrl.dispose();
    nameCtrl.dispose();
    areaCtrl.dispose();
    descCtrl.dispose();
  }

  Future<void> _showAssignDrawingsDialog(
    BuildContext context,
    WidgetRef ref,
    Project project,
  ) async {
    final drawings = ref.read(drawingsListControllerProvider).drawings;
    await showDialog<void>(
      context: context,
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final current = ref
                  .watch(projectsControllerProvider)
                  .projects
                  .where((p) => p.id == project.id)
                  .firstOrNull ??
              project;
          return AlertDialog(
            title: Text('Package Drawings · ${current.jobNumber}'),
            content: SizedBox(
              width: 420,
              child: drawings.isEmpty
                  ? const Text('No drawings uploaded yet.')
                  : ListView(
                      shrinkWrap: true,
                      children: drawings.map((d) {
                        final checked = current.drawingIds.contains(d.id);
                        return CheckboxListTile(
                          value: checked,
                          title: Text(d.name, style: const TextStyle(fontSize: 13)),
                          subtitle: Text('${d.fileType} · ${d.pageCount} page(s)'),
                          onChanged: (_) => ref
                              .read(projectsControllerProvider.notifier)
                              .toggleDrawingInProject(current.id, d.id),
                        );
                      }).toList(),
                    ),
            ),
            actions: [
              ElevatedButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Done')),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(projectsControllerProvider);
    final controller = ref.read(projectsControllerProvider.notifier);
    final drawings = ref.watch(drawingsListControllerProvider).drawings;
    final themeState = ref.watch(themeControllerProvider);
    final isOutdoor = themeState.isOutdoorActive;
    final isDark = themeState.isDarkActive;

    final surfaceColor = isOutdoor
        ? AppColors.outdoorSurface
        : (isDark ? AppColors.darkSurface : AppColors.lightSurface);
    final outlineColor = isOutdoor
        ? AppColors.outdoorOutline
        : (isDark ? AppColors.darkOutline : AppColors.lightOutline);
    final textColor = isOutdoor
        ? AppColors.outdoorText
        : (isDark ? AppColors.darkText : AppColors.lightText);
    final secondaryTextColor = isOutdoor
        ? AppColors.outdoorSecondaryText
        : (isDark ? AppColors.darkSecondaryText : AppColors.lightSecondaryText);
    final primaryColor = isOutdoor
        ? AppColors.outdoorPrimary
        : (isDark ? AppColors.darkPrimary : AppColors.lightPrimary);

    final filtered = state.filteredProjects;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Projects'),
        actions: [
          IconButton(
            tooltip: 'Create Project',
            icon: Icon(Icons.create_new_folder_outlined, color: primaryColor),
            onPressed: () => _showCreateProjectDialog(context, ref),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('New Project'),
        onPressed: () => _showCreateProjectDialog(context, ref),
      ),
      body: RefreshIndicator(
        onRefresh: () => controller.loadProjects(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: 'Search by project name, job number, or area...',
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onChanged: controller.setSearchQuery,
            ),
            const SizedBox(height: 14),
            if (filtered.isEmpty)
              Card(
                elevation: 0,
                color: surfaceColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: outlineColor),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    children: [
                      Icon(Icons.folder_open_rounded, size: 40, color: secondaryTextColor),
                      const SizedBox(height: 10),
                      Text(
                        'No engineering projects yet.\nTap "New Project" to organize drawings by job number and area.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: secondaryTextColor),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...filtered.map((project) {
                final projectDrawings =
                    drawings.where((d) => project.drawingIds.contains(d.id)).toList();
                final approvedCount = projectDrawings.where((d) => d.isApproved).length;
                final totalPages = projectDrawings.fold<int>(0, (s, d) => s + d.pageCount);
                final isOfflineReady = project.offlineStatus == PackageOfflineStatus.offlineReady;

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  elevation: 0,
                  color: surfaceColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: outlineColor, width: isOutdoor ? 1.5 : 1.0),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: primaryColor.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                project.jobNumber,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: primaryColor,
                                ),
                              ),
                            ),
                            if (project.area.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Text(
                                project.area,
                                style: TextStyle(fontSize: 11.5, color: secondaryTextColor),
                              ),
                            ],
                            const Spacer(),
                            IconButton(
                              tooltip: isOfflineReady ? 'Remove offline flag' : 'Mark offline ready',
                              icon: Icon(
                                isOfflineReady ? Icons.offline_pin_rounded : Icons.download_for_offline_outlined,
                                color: isOfflineReady ? const Color(0xFF2E7D32) : secondaryTextColor,
                              ),
                              onPressed: () => controller.markPackageOfflineReady(project.id, !isOfflineReady),
                            ),
                            IconButton(
                              tooltip: 'Delete project',
                              icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                              onPressed: () => controller.deleteProject(project.id),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          project.name,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: textColor),
                        ),
                        if (project.description.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(project.description, style: TextStyle(fontSize: 12, color: secondaryTextColor)),
                        ],
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 12,
                          runSpacing: 6,
                          children: [
                            _statChip('${projectDrawings.length} drawings', outlineColor, textColor),
                            _statChip('$totalPages sheets', outlineColor, textColor),
                            _statChip('$approvedCount approved', outlineColor, textColor),
                            _statChip(
                              project.offlineStatus.label,
                              isOfflineReady ? const Color(0xFF2E7D32) : outlineColor,
                              isOfflineReady ? const Color(0xFF2E7D32) : secondaryTextColor,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: primaryColor,
                              side: BorderSide(color: primaryColor),
                            ),
                            icon: const Icon(Icons.library_add_check_outlined, size: 16),
                            label: const Text('Manage Drawings'),
                            onPressed: () => _showAssignDrawingsDialog(context, ref, project),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _statChip(String label, Color borderColor, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: textColor),
      ),
    );
  }
}
