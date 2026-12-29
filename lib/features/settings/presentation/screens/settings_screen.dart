import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/settings/app_preferences_controller.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/glove_mode_controller.dart';
import '../../../../core/theme/theme_controller.dart';
import '../../../field_sessions/data/field_session_repository.dart';
import '../../../markup/domain/models/drawing_calibration.dart';
import '../../../markup/domain/models/drawing_lifecycle.dart';
import '../../../markup/presentation/controllers/drawings_list_controller.dart';
import '../../../markup/presentation/controllers/field_issues_controller.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);
    final prefsCtrl = ref.read(appPreferencesProvider.notifier);
    final themeState = ref.watch(themeControllerProvider);
    final themeCtrl = ref.read(themeControllerProvider.notifier);
    final gloveState = ref.watch(gloveModeProvider);
    final gloveCtrl = ref.read(gloveModeProvider.notifier);
    final sessionState = ref.watch(fieldSessionsControllerProvider);
    final sessionCtrl = ref.read(fieldSessionsControllerProvider.notifier);
    final drawingsCount = ref.watch(drawingsListControllerProvider).drawings.length;
    final openIssues = ref.watch(fieldIssuesControllerProvider).openCount;

    final isOutdoor = themeState.isOutdoorActive;
    final isDark = themeState.isDarkActive;
    final primaryColor = isOutdoor
        ? AppColors.outdoorPrimary
        : (isDark ? AppColors.darkPrimary : AppColors.lightPrimary);
    final outlineColor = isOutdoor
        ? AppColors.outdoorOutline
        : (isDark ? AppColors.darkOutline : AppColors.lightOutline);
    final surfaceColor = isOutdoor
        ? AppColors.outdoorSurface
        : (isDark ? AppColors.darkSurface : AppColors.lightSurface);
    final textColor = isOutdoor
        ? AppColors.outdoorText
        : (isDark ? AppColors.darkText : AppColors.lightText);

    final activeSession = sessionState.activeSession;
    final lastSyncText = prefs.lastSyncAt != null
        ? DateFormat('MMM d, yyyy · HH:mm').format(prefs.lastSyncAt!)
        : 'Not synced yet';

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _sectionCard(
            title: 'Engineer & Field Session',
            surfaceColor: surfaceColor,
            outlineColor: outlineColor,
            primaryColor: primaryColor,
            isOutdoor: isOutdoor,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Engineer Identity', style: TextStyle(color: textColor, fontWeight: FontWeight.w600)),
                subtitle: Text(prefs.engineerName),
                trailing: Icon(Icons.edit_rounded, color: primaryColor),
                onTap: () async {
                  final ctrl = TextEditingController(text: prefs.engineerName);
                  final saved = await showDialog<String>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Engineer Name'),
                      content: TextField(controller: ctrl, autofocus: true),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                        ElevatedButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('Save')),
                      ],
                    ),
                  );
                  ctrl.dispose();
                  if (saved != null) await prefsCtrl.setEngineerName(saved);
                },
              ),
              const SizedBox(height: 6),
              DropdownButtonFormField<UserRole>(
                value: prefs.userRole,
                decoration: const InputDecoration(
                  labelText: 'User Role (Offline RBAC)',
                  helperText: 'Controls QA-QC / PE seals & reopen access (tie to server auth in prod)',
                  border: OutlineInputBorder(),
                ),
                items: UserRole.values
                    .map((r) => DropdownMenuItem(value: r, child: Text(r.displayName)))
                    .toList(),
                onChanged: (r) {
                  if (r != null) prefsCtrl.setUserRole(r);
                },
              ),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  activeSession != null ? 'Active Session: ${activeSession.projectName}' : 'No Active Field Session',
                  style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  activeSession != null
                      ? 'Started ${DateFormat('HH:mm').format(activeSession.startedAt)} · ${activeSession.drawingIds.length} drawing(s)'
                      : 'Start a session to track your site visit & export a Field Session Report.',
                ),
                trailing: activeSession != null
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Copy Field Session Report',
                            icon: Icon(Icons.description_outlined, color: primaryColor),
                            onPressed: () {
                              final report = activeSession.toMarkdownReport(
                                openIssuesCount: openIssues,
                                totalDrawingsCount: drawingsCount,
                              );
                              Clipboard.setData(ClipboardData(text: report));
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Field Session Report copied to clipboard.')),
                              );
                            },
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
                            onPressed: () => sessionCtrl.endSession(activeSession.id),
                            child: const Text('End'),
                          ),
                        ],
                      )
                    : ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: primaryColor, foregroundColor: Colors.white),
                        onPressed: () => sessionCtrl.startSession(engineerName: prefs.engineerName),
                        child: const Text('Start'),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _sectionCard(
            title: 'Display & Desert Theme',
            surfaceColor: surfaceColor,
            outlineColor: outlineColor,
            primaryColor: primaryColor,
            isOutdoor: isOutdoor,
            children: [
              ...AppThemeMode.values.map(
                (mode) => RadioListTile<AppThemeMode>(
                  contentPadding: EdgeInsets.zero,
                  title: Text(mode.label, style: TextStyle(fontSize: 13.5, color: textColor)),
                  value: mode,
                  groupValue: themeState.themeMode,
                  activeColor: primaryColor,
                  onChanged: (m) {
                    if (m != null) themeCtrl.setThemeMode(m);
                  },
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Manual Sunlight Override', style: TextStyle(color: textColor)),
                subtitle: const Text('Force high-contrast Outdoor mode in Auto'),
                activeColor: primaryColor,
                value: themeState.manualOutdoorOverride,
                onChanged: (v) => themeCtrl.setManualOutdoorOverride(v),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _sectionCard(
            title: 'Stylus, Palm Rejection & Gloves',
            surfaceColor: surfaceColor,
            outlineColor: outlineColor,
            primaryColor: primaryColor,
            isOutdoor: isOutdoor,
            children: [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Glove Mode (≥ 56dp targets, ≥ 4px pen)', style: TextStyle(color: textColor)),
                activeColor: primaryColor,
                value: gloveState.isGloveMode,
                onChanged: (v) => gloveCtrl.setGloveMode(v),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Default Stylus-Only / Palm Rejection', style: TextStyle(color: textColor)),
                subtitle: const Text('Touch pans & zooms; active stylus draws'),
                activeColor: primaryColor,
                value: prefs.defaultStylusOnly,
                onChanged: prefsCtrl.setDefaultStylusOnly,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Pressure Sensitivity Enabled', style: TextStyle(color: textColor)),
                subtitle: const Text('Gracefully falls back on fixed-pressure hardware'),
                activeColor: primaryColor,
                value: prefs.defaultPressureEnabled,
                onChanged: prefsCtrl.setDefaultPressureEnabled,
              ),
            ],
          ),
          const SizedBox(height: 12),
          _sectionCard(
            title: 'Units, Sync & Export Preferences',
            surfaceColor: surfaceColor,
            outlineColor: outlineColor,
            primaryColor: primaryColor,
            isOutdoor: isOutdoor,
            children: [
              DropdownButtonFormField<MeasurementUnit>(
                value: prefs.defaultMeasurementUnit,
                decoration: const InputDecoration(
                  labelText: 'Default Measurement Unit',
                  border: OutlineInputBorder(),
                ),
                items: MeasurementUnit.values
                    .map((u) => DropdownMenuItem(value: u, child: Text('${u.displayName} (${u.symbol})')))
                    .toList(),
                onChanged: (u) {
                  if (u != null) prefsCtrl.setDefaultMeasurementUnit(u);
                },
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Offline-Only Mode', style: TextStyle(color: textColor)),
                subtitle: const Text('Keep all work local until connectivity is verified'),
                activeColor: primaryColor,
                value: prefs.offlineOnlyMode,
                onChanged: prefsCtrl.setOfflineOnlyMode,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Include Change List Appendix in PDF Export', style: TextStyle(color: textColor)),
                activeColor: primaryColor,
                value: prefs.includeExportAppendix,
                onChanged: prefsCtrl.setIncludeExportAppendix,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Last Successful Sync', style: TextStyle(color: textColor, fontWeight: FontWeight.w600)),
                subtitle: Text(lastSyncText),
                trailing: OutlinedButton(
                  onPressed: () async {
                    await prefsCtrl.markSynced();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Sync checkpoint updated locally.')),
                      );
                    }
                  },
                  child: const Text('Mark Synced'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required Color surfaceColor,
    required Color outlineColor,
    required Color primaryColor,
    required bool isOutdoor,
    required List<Widget> children,
  }) {
    return Card(
      elevation: 0,
      color: surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: outlineColor, width: isOutdoor ? 1.5 : 1.0),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
                color: primaryColor,
              ),
            ),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }
}
