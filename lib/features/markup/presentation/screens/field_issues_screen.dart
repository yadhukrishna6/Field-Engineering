import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_controller.dart';
import '../../domain/models/field_issue.dart';
import '../controllers/drawings_list_controller.dart';
import '../controllers/field_issues_controller.dart';
import '../widgets/field_issues_sheet.dart';

class FieldIssuesScreen extends ConsumerStatefulWidget {
  const FieldIssuesScreen({super.key});

  @override
  ConsumerState<FieldIssuesScreen> createState() => _FieldIssuesScreenState();
}

class _FieldIssuesScreenState extends ConsumerState<FieldIssuesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fieldIssuesControllerProvider);
    final controller = ref.read(fieldIssuesControllerProvider.notifier);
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

    final filtered = state.filteredIssues;

    return Scaffold(
      appBar: AppBar(
        title: Text('Field Issues (${state.openCount} open)'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Log Issue'),
        onPressed: () => FieldIssuesSheet.show(
          context,
          currentDrawing: drawings.firstOrNull,
          isOutdoor: isOutdoor,
          isDark: isDark,
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => controller.loadIssues(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: 'Search issue #, title, drawing, engineer, callout...',
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onChanged: controller.setSearchQuery,
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ChoiceChip(
                    label: const Text('All'),
                    selected: state.statusFilter == null,
                    onSelected: (_) => controller.setStatusFilter(null),
                  ),
                  const SizedBox(width: 6),
                  ...FieldIssueStatus.values.map(
                    (status) => Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: Text(status.label),
                        selected: state.statusFilter == status,
                        onSelected: (_) => controller.setStatusFilter(status),
                      ),
                    ),
                  ),
                ],
              ),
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
                  child: Text(
                    'No field issues match your filter.\nTap "Log Issue" to create one.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: secondaryTextColor),
                  ),
                ),
              )
            else
              ...filtered.map((issue) {
                return Card(
                  margin: const EdgeInsets.only(bottom: 10),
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
                            Text(
                              issue.calloutRef != null
                                  ? '${issue.issueNumber} · ${issue.calloutRef}'
                                  : issue.issueNumber,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: primaryColor,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: issue.priority.color.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                issue.priority.label.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                  color: issue.priority.color,
                                ),
                              ),
                            ),
                            const Spacer(),
                            DropdownButton<FieldIssueStatus>(
                              value: issue.status,
                              isDense: true,
                              underline: const SizedBox.shrink(),
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: issue.status.color,
                              ),
                              items: FieldIssueStatus.values
                                  .map((s) => DropdownMenuItem(value: s, child: Text(s.label)))
                                  .toList(),
                              onChanged: (s) {
                                if (s != null) {
                                  controller.updateIssueStatus(issue.id, s);
                                }
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          issue.title,
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: textColor),
                        ),
                        if (issue.description.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(issue.description, style: TextStyle(fontSize: 12, color: secondaryTextColor)),
                        ],
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            Text(
                              '${issue.drawingName} (p.${issue.pageNumber})',
                              style: TextStyle(fontSize: 11, color: secondaryTextColor),
                            ),
                            Text(
                              'Assigned: ${issue.assignedEngineer}',
                              style: TextStyle(fontSize: 11, color: secondaryTextColor),
                            ),
                            if (issue.locationDescription != null)
                              Text(
                                'Location: ${issue.locationDescription}',
                                style: TextStyle(fontSize: 11, color: secondaryTextColor),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton.icon(
                              icon: const Icon(Icons.open_in_new_rounded, size: 16),
                              label: const Text('Open Drawing'),
                              onPressed: () {
                                final dwg = drawings.where((d) => d.id == issue.drawingId).firstOrNull;
                                if (dwg != null) {
                                  context.push('/drawings/${dwg.id}/edit', extra: dwg);
                                }
                              },
                            ),
                            IconButton(
                              tooltip: 'Delete issue',
                              icon: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
                              onPressed: () => controller.deleteIssue(issue.id),
                            ),
                          ],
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
}
