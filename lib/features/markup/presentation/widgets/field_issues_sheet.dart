import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/models/drawing_file.dart';
import '../../domain/models/field_issue.dart';
import '../controllers/field_issues_controller.dart';

class FieldIssuesSheet extends ConsumerStatefulWidget {
  final DrawingFile? currentDrawing;
  final int currentPage;
  final String? initialCalloutRef;
  final double? initialX;
  final double? initialY;
  final bool isOutdoor;
  final bool isDark;
  final ValueChanged<FieldIssue>? onJumpToIssue;

  const FieldIssuesSheet({
    super.key,
    this.currentDrawing,
    this.currentPage = 1,
    this.initialCalloutRef,
    this.initialX,
    this.initialY,
    required this.isOutdoor,
    required this.isDark,
    this.onJumpToIssue,
  });

  static Future<void> show(
    BuildContext context, {
    DrawingFile? currentDrawing,
    int currentPage = 1,
    String? initialCalloutRef,
    double? initialX,
    double? initialY,
    required bool isOutdoor,
    required bool isDark,
    ValueChanged<FieldIssue>? onJumpToIssue,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: 0.88,
        child: FieldIssuesSheet(
          currentDrawing: currentDrawing,
          currentPage: currentPage,
          initialCalloutRef: initialCalloutRef,
          initialX: initialX,
          initialY: initialY,
          isOutdoor: isOutdoor,
          isDark: isDark,
          onJumpToIssue: onJumpToIssue,
        ),
      ),
    );
  }

  @override
  ConsumerState<FieldIssuesSheet> createState() => _FieldIssuesSheetState();
}

class _FieldIssuesSheetState extends ConsumerState<FieldIssuesSheet> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showCreateIssueDialog(BuildContext context) async {
    final titleCtrl = TextEditingController(
      text: widget.initialCalloutRef != null
          ? 'Issue for ${widget.initialCalloutRef}'
          : '',
    );
    final descCtrl = TextEditingController();
    final engineerCtrl = TextEditingController(text: 'Field Engineer');
    final locationCtrl = TextEditingController();
    FieldIssuePriority priority = FieldIssuePriority.medium;

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('New Field Issue'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Issue title',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Description / observation',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<FieldIssuePriority>(
                  value: priority,
                  decoration: const InputDecoration(
                    labelText: 'Priority',
                    border: OutlineInputBorder(),
                  ),
                  items: FieldIssuePriority.values
                      .map((p) => DropdownMenuItem(value: p, child: Text(p.label)))
                      .toList(),
                  onChanged: (p) {
                    if (p != null) setDialogState(() => priority = p);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: engineerCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Assigned engineer',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: locationCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Manual location (if GPS unavailable)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                if (titleCtrl.text.trim().isEmpty) return;
                Navigator.of(ctx).pop(true);
              },
              child: const Text('Create Issue'),
            ),
          ],
        ),
      ),
    );

    if (created == true && mounted) {
      await ref.read(fieldIssuesControllerProvider.notifier).createIssue(
            drawingId: widget.currentDrawing?.id ?? 'general',
            drawingName: widget.currentDrawing?.name ?? 'General Site',
            pageNumber: widget.currentPage,
            x: widget.initialX,
            y: widget.initialY,
            title: titleCtrl.text,
            description: descCtrl.text,
            priority: priority,
            assignedEngineer: engineerCtrl.text,
            calloutRef: widget.initialCalloutRef,
            locationDescription: locationCtrl.text.trim().isEmpty
                ? null
                : locationCtrl.text.trim(),
          );
    }

    titleCtrl.dispose();
    descCtrl.dispose();
    engineerCtrl.dispose();
    locationCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(fieldIssuesControllerProvider);
    final controller = ref.read(fieldIssuesControllerProvider.notifier);

    final surfaceColor = widget.isOutdoor
        ? AppColors.outdoorSurface
        : (widget.isDark ? AppColors.darkSurface : AppColors.lightSurface);
    final outlineColor = widget.isOutdoor
        ? AppColors.outdoorOutline
        : (widget.isDark ? AppColors.darkOutline : AppColors.lightOutline);
    final textColor = widget.isOutdoor
        ? AppColors.outdoorText
        : (widget.isDark ? AppColors.darkText : AppColors.lightText);
    final secondaryTextColor = widget.isOutdoor
        ? AppColors.outdoorSecondaryText
        : (widget.isDark ? AppColors.darkSecondaryText : AppColors.lightSecondaryText);
    final primaryColor = widget.isOutdoor
        ? AppColors.outdoorPrimary
        : (widget.isDark ? AppColors.darkPrimary : AppColors.lightPrimary);

    final filtered = state.filteredIssues;

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border.all(color: outlineColor, width: widget.isOutdoor ? 1.5 : 1.0),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
            child: Row(
              children: [
                Icon(Icons.report_problem_outlined, color: primaryColor, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Field Issues (${filtered.length})',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: textColor),
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Log Issue'),
                  onPressed: () => _showCreateIssueDialog(context),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded, size: 18),
                hintText: 'Search issue #, title, drawing, engineer, callout...',
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onChanged: controller.setSearchQuery,
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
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
          Divider(color: outlineColor, height: 1),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      'No field issues found.\nTap "Log Issue" to record an observation.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: secondaryTextColor),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(14),
                    itemCount: filtered.length,
                    itemBuilder: (context, idx) {
                      final issue = filtered[idx];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: outlineColor),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: primaryColor.withOpacity(0.14),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      issue.calloutRef != null
                                          ? '${issue.issueNumber} · ${issue.calloutRef}'
                                          : issue.issueNumber,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.bold,
                                        color: primaryColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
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
                                      fontSize: 11,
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
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: textColor,
                                ),
                              ),
                              if (issue.description.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  issue.description,
                                  style: TextStyle(fontSize: 12, color: secondaryTextColor),
                                ),
                              ],
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 10,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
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
                                      'Loc: ${issue.locationDescription}',
                                      style: TextStyle(fontSize: 11, color: secondaryTextColor),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  if (widget.onJumpToIssue != null &&
                                      issue.x != null &&
                                      issue.y != null)
                                    TextButton.icon(
                                      icon: const Icon(Icons.my_location_rounded, size: 16),
                                      label: const Text('Go to Location'),
                                      onPressed: () {
                                        Navigator.of(context).pop();
                                        widget.onJumpToIssue!(issue);
                                      },
                                    ),
                                  IconButton(
                                    tooltip: 'Delete issue',
                                    icon: const Icon(Icons.delete_outline_rounded, size: 18, color: Colors.redAccent),
                                    onPressed: () => controller.deleteIssue(issue.id),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
