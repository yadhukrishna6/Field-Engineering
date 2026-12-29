import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/theme_controller.dart';
import '../controllers/drawings_list_controller.dart';
import '../widgets/dashed_upload_card.dart';
import '../widgets/sync_status_chip.dart';
import '../widgets/upload_drawing_sheet.dart';

enum _DrawingFilter { all, pdf, image, approved, draft }

class DrawingsScreen extends ConsumerStatefulWidget {
  const DrawingsScreen({super.key});

  @override
  ConsumerState<DrawingsScreen> createState() => _DrawingsScreenState();
}

class _DrawingsScreenState extends ConsumerState<DrawingsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';
  _DrawingFilter _activeFilter = _DrawingFilter.all;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(drawingsListControllerProvider);
    final themeState = ref.watch(themeControllerProvider);
    final isOutdoor = themeState.isOutdoorActive;
    final isDark = themeState.isDarkActive;
    final textColor = isOutdoor
        ? AppColors.outdoorText
        : (isDark ? AppColors.darkText : AppColors.lightText);
    final secondaryTextColor = isOutdoor
        ? AppColors.outdoorSecondaryText
        : (isDark ? AppColors.darkSecondaryText : AppColors.lightSecondaryText);
    final surfaceColor = isOutdoor
        ? AppColors.outdoorSurface
        : (isDark ? AppColors.darkSurface : AppColors.lightSurface);
    final outlineColor = isOutdoor
        ? AppColors.outdoorOutline
        : (isDark ? AppColors.darkOutline : AppColors.lightOutline);
    final chipColor = isOutdoor
        ? AppColors.outdoorChip
        : (isDark ? AppColors.darkChip : AppColors.lightChip);
    final primaryColor = isOutdoor
        ? AppColors.outdoorPrimary
        : (isDark ? AppColors.darkPrimary : AppColors.lightPrimary);

    final q = _searchQuery.trim().toLowerCase();
    final filteredDrawings = state.drawings.where((d) {
      if (_activeFilter == _DrawingFilter.pdf && !d.isPdf) return false;
      if (_activeFilter == _DrawingFilter.image && d.isPdf) return false;
      if (_activeFilter == _DrawingFilter.approved && !d.isApproved) return false;
      if (_activeFilter == _DrawingFilter.draft && d.isApproved) return false;
      if (q.isEmpty) return true;
      return d.name.toLowerCase().contains(q) ||
          (d.jobNumber?.toLowerCase().contains(q) ?? false) ||
          (d.drawingNumber?.toLowerCase().contains(q) ?? false) ||
          (d.projectName?.toLowerCase().contains(q) ?? false) ||
          (d.revision?.toLowerCase().contains(q) ?? false);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Drawings'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: Center(child: SyncStatusChip()),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(drawingsListControllerProvider.notifier).loadDrawings(),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            DashedUploadCard(
              onTap: () => UploadDrawingSheet.show(
                context,
                onDrawingSelected: (path, name, fileType, pageCount, job, dwg, rev, project, title, tokens, bytes) async {
                  final newDrawing = await ref.read(drawingsListControllerProvider.notifier).addDrawing(
                    name: name,
                    fileType: fileType,
                    pageCount: pageCount,
                    localPath: path,
                    fileBytes: bytes,
                    jobNumber: job,
                    drawingNumber: dwg,
                    revision: rev,
                    projectName: project,
                    title: title,
                    extractedTokens: tokens,
                  );
                  if (context.mounted) {
                    context.push('/drawings/${newDrawing.id}', extra: newDrawing);
                  }
                },
              ),
            ),
            const SizedBox(height: 16),

            // Search bar (name, job #, drawing #, project, revision)
            TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: 'Search name, job #, drawing #, project, or revision...',
                isDense: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                suffixIcon: _searchQuery.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear_rounded, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _searchQuery = '');
                        },
                      ),
              ),
              onChanged: (val) => setState(() => _searchQuery = val),
            ),
            const SizedBox(height: 10),

            // Filter chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _filterChip('All', _DrawingFilter.all),
                  const SizedBox(width: 6),
                  _filterChip('PDF', _DrawingFilter.pdf),
                  const SizedBox(width: 6),
                  _filterChip('Image', _DrawingFilter.image),
                  const SizedBox(width: 6),
                  _filterChip('Approved', _DrawingFilter.approved),
                  const SizedBox(width: 6),
                  _filterChip('Draft', _DrawingFilter.draft),
                ],
              ),
            ),
            const SizedBox(height: 14),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${filteredDrawings.length} of ${state.drawings.length} drawings',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: secondaryTextColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            if (state.isLoading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (filteredDrawings.isEmpty)
              Padding(
                padding: const EdgeInsets.all(32),
                child: Center(
                  child: Text(
                    state.drawings.isEmpty
                        ? 'No drawings uploaded yet.\nTap upload to add a technical drawing.'
                        : 'No drawings match your search or filter.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: secondaryTextColor),
                  ),
                ),
              )
            else
              ...filteredDrawings.map((drawing) {
                final dateStr = DateFormat('MMM d, yyyy').format(drawing.createdAt);
                final pageStr = '${drawing.pageCount} ${drawing.pageCount == 1 ? 'page' : 'pages'}';
                final isOfflineLocal = !kIsWeb &&
                    drawing.localPath.isNotEmpty &&
                    (drawing.localPath.startsWith('assets/') || File(drawing.localPath).existsSync());

                return Card(
                  elevation: 0,
                  color: surfaceColor,
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: outlineColor, width: isOutdoor ? 1.5 : 1.0),
                  ),
                  child: InkWell(
                    onTap: () => context.push('/drawings/${drawing.id}', extra: drawing),
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: primaryColor.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              drawing.isPdf ? Icons.picture_as_pdf_rounded : Icons.image_rounded,
                              color: primaryColor,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        drawing.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                          color: textColor,
                                        ),
                                      ),
                                    ),
                                    if (drawing.isApproved)
                                      Container(
                                        margin: const EdgeInsets.only(left: 6),
                                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF2E7D32),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: const Text(
                                          'APPROVED',
                                          style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.bold, color: Colors.white),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  [
                                    if (drawing.drawingNumber != null && drawing.drawingNumber!.isNotEmpty)
                                      drawing.drawingNumber!,
                                    if (drawing.revision != null && drawing.revision!.isNotEmpty)
                                      drawing.revision!,
                                    pageStr,
                                    dateStr,
                                  ].join(' · '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11.5, color: secondaryTextColor),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (isOfflineLocal)
                            const Padding(
                              padding: EdgeInsets.only(right: 6),
                              child: Tooltip(
                                message: 'Available offline',
                                child: Icon(Icons.offline_pin_rounded, size: 18, color: Color(0xFF2E7D32)),
                              ),
                            ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: chipColor,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              drawing.fileType.toUpperCase(),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: primaryColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.chevron_right_rounded, color: Colors.grey, size: 20),
                        ],
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String label, _DrawingFilter filter) {
    return ChoiceChip(
      label: Text(label),
      selected: _activeFilter == filter,
      onSelected: (_) => setState(() => _activeFilter = filter),
    );
  }
}
