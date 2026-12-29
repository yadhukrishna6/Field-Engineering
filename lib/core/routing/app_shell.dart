import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../theme/app_colors.dart';
import '../theme/glove_mode_controller.dart';
import '../theme/theme_controller.dart';
import '../../features/markup/presentation/controllers/field_issues_controller.dart';

/// Adaptive 5-destination shell for FieldDraw:
/// - Landscape tablet / wide screen (>= 768dp): left NavigationRail
/// - Portrait / phone: bottom NavigationBar
class AppShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const AppShell({
    super.key,
    required this.navigationShell,
  });

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeState = ref.watch(themeControllerProvider);
    final gloveState = ref.watch(gloveModeProvider);
    final openIssues = ref.watch(fieldIssuesControllerProvider).openCount;
    final isOutdoor = themeState.isOutdoorActive;
    final isDark = themeState.isDarkActive;
    final isGlove = gloveState.isGloveMode;

    final surfaceColor = isOutdoor
        ? AppColors.outdoorSurface
        : (isDark ? AppColors.darkSurface : AppColors.lightSurface);
    final outlineColor = isOutdoor
        ? AppColors.outdoorOutline
        : (isDark ? AppColors.darkOutline : AppColors.lightOutline);
    final primaryColor = isOutdoor
        ? AppColors.outdoorPrimary
        : (isDark ? AppColors.darkPrimary : AppColors.lightPrimary);

    final isWide = MediaQuery.of(context).size.width >= 768;

    Widget issuesIcon(IconData icon) {
      if (openIssues <= 0) return Icon(icon);
      return Badge(
        label: Text('$openIssues', style: const TextStyle(fontSize: 9)),
        backgroundColor: const Color(0xFFE06A26),
        child: Icon(icon),
      );
    }

    if (isWide) {
      return Scaffold(
        body: Row(
          children: [
            Container(
              decoration: BoxDecoration(
                color: surfaceColor,
                border: Border(
                  right: BorderSide(color: outlineColor, width: isOutdoor ? 1.5 : 1.0),
                ),
              ),
              child: NavigationRail(
                selectedIndex: navigationShell.currentIndex,
                onDestinationSelected: _onDestinationSelected,
                backgroundColor: surfaceColor,
                indicatorColor: primaryColor.withOpacity(0.18),
                selectedIconTheme: IconThemeData(color: primaryColor, size: isGlove ? 28 : 24),
                selectedLabelTextStyle: TextStyle(
                  color: primaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
                labelType: NavigationRailLabelType.all,
                minWidth: isGlove ? 80 : 68,
                destinations: [
                  const NavigationRailDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home_rounded),
                    label: Text('Home'),
                  ),
                  const NavigationRailDestination(
                    icon: Icon(Icons.architecture_outlined),
                    selectedIcon: Icon(Icons.architecture_rounded),
                    label: Text('Drawings'),
                  ),
                  const NavigationRailDestination(
                    icon: Icon(Icons.folder_outlined),
                    selectedIcon: Icon(Icons.folder_rounded),
                    label: Text('Projects'),
                  ),
                  NavigationRailDestination(
                    icon: issuesIcon(Icons.report_problem_outlined),
                    selectedIcon: issuesIcon(Icons.report_problem_rounded),
                    label: const Text('Issues'),
                  ),
                  const NavigationRailDestination(
                    icon: Icon(Icons.settings_outlined),
                    selectedIcon: Icon(Icons.settings_rounded),
                    label: Text('Settings'),
                  ),
                ],
              ),
            ),
            Expanded(child: navigationShell),
          ],
        ),
      );
    }

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: outlineColor, width: isOutdoor ? 1.5 : 1.0),
          ),
        ),
        child: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: _onDestinationSelected,
          backgroundColor: surfaceColor,
          indicatorColor: primaryColor.withOpacity(0.18),
          height: isGlove ? 72 : 64,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            const NavigationDestination(
              icon: Icon(Icons.architecture_outlined),
              selectedIcon: Icon(Icons.architecture_rounded),
              label: 'Drawings',
            ),
            const NavigationDestination(
              icon: Icon(Icons.folder_outlined),
              selectedIcon: Icon(Icons.folder_rounded),
              label: 'Projects',
            ),
            NavigationDestination(
              icon: issuesIcon(Icons.report_problem_outlined),
              selectedIcon: issuesIcon(Icons.report_problem_rounded),
              label: 'Issues',
            ),
            const NavigationDestination(
              icon: Icon(Icons.settings_outlined),
              selectedIcon: Icon(Icons.settings_rounded),
              label: 'Settings',
            ),
          ],
        ),
      ),
    );
  }
}
