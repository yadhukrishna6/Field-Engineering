import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/markup/domain/models/drawing_file.dart';
import '../../features/markup/presentation/screens/home_screen.dart';
import '../../features/markup/presentation/screens/drawings_screen.dart';
import '../../features/markup/presentation/screens/drawing_detail_screen.dart';
import '../../features/markup/presentation/screens/field_issues_screen.dart';
import '../../features/markup/presentation/screens/markup_editor_screen.dart';
import '../../features/projects/presentation/screens/projects_screen.dart';
import '../../features/settings/presentation/screens/settings_screen.dart';
import 'app_shell.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final GoRouter appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/',
  routes: [
    // Adaptive 5-destination navigation shell
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return AppShell(navigationShell: navigationShell);
      },
      branches: [
        // 1. Home
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/',
              name: 'home',
              builder: (context, state) => const HomeScreen(),
            ),
          ],
        ),
        // 2. Drawings Library
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/drawings',
              name: 'drawings',
              builder: (context, state) => const DrawingsScreen(),
            ),
          ],
        ),
        // 3. Projects
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/projects',
              name: 'projects',
              builder: (context, state) => const ProjectsScreen(),
            ),
          ],
        ),
        // 4. Field Issues
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/issues',
              name: 'issues',
              builder: (context, state) => const FieldIssuesScreen(),
            ),
          ],
        ),
        // 5. Settings
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/settings',
              name: 'settings',
              builder: (context, state) => const SettingsScreen(),
            ),
          ],
        ),
      ],
    ),

    // Full-screen Drawing Detail & Editor routes (outside shell for max canvas area)
    GoRoute(
      parentNavigatorKey: _rootNavigatorKey,
      path: '/drawings/:id',
      name: 'drawing-detail',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        final extra = state.extra as DrawingFile?;
        return DrawingDetailScreen(
          drawingId: id,
          initialDrawing: extra,
        );
      },
      routes: [
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: 'edit',
          name: 'markup-editor',
          builder: (context, state) {
            final id = state.pathParameters['id'] ?? '';
            final extra = state.extra as DrawingFile?;
            final drawing = extra ??
                DrawingFile(
                  id: id,
                  name: 'Drawing $id',
                  fileType: 'PDF',
                  pageCount: 1,
                  localPath: 'assets/sample_drawings/pid_drawing_sample.pdf',
                  createdAt: DateTime.now(),
                );
            return MarkupEditorScreen(drawing: drawing);
          },
        ),
      ],
    ),
  ],
);
