import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/phase_placeholder_screen.dart';
import '../../features/shell/presentation/foundation_shell_screen.dart';
import 'app_routes.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: AppRoutes.dashboard,
    routes: [
      GoRoute(
        path: AppRoutes.onboarding,
        name: 'onboarding',
        builder: (context, state) => const PhasePlaceholderScreen(
          title: 'Onboarding',
          description: 'Welcome flow will be built in Phase 4.',
          icon: Icons.waving_hand_outlined,
        ),
      ),
      GoRoute(
        path: AppRoutes.dashboard,
        name: 'dashboard',
        builder: (context, state) => const FoundationShellScreen(),
      ),
      GoRoute(
        path: AppRoutes.scan,
        name: 'scan',
        builder: (context, state) => const PhasePlaceholderScreen(
          title: 'Document Scanner',
          description:
              'Native ML Kit document scanning & multi-page capture arrives in Phase 2.',
          icon: Icons.document_scanner_outlined,
        ),
      ),
      GoRoute(
        path: AppRoutes.processing,
        name: 'processing',
        builder: (context, state) {
          final documentId = state.pathParameters['documentId'] ?? '';
          return PhasePlaceholderScreen(
            title: 'Processing',
            description:
                '5-stage scan, optimize, OCR, and chunking pipeline for "$documentId" arrives in Phase 2.',
            icon: Icons.auto_awesome_motion_outlined,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.documents,
        name: 'documents',
        builder: (context, state) => const PhasePlaceholderScreen(
          title: 'Documents Library',
          description:
              'Search, category filters, and status badges arrive in Phase 4.',
          icon: Icons.folder_outlined,
        ),
      ),
      GoRoute(
        path: AppRoutes.documentDetail,
        name: 'documentDetail',
        builder: (context, state) {
          final documentId = state.pathParameters['documentId'] ?? '';
          final page = state.uri.queryParameters['page'];
          final highlight = state.uri.queryParameters['highlight'];
          return PhasePlaceholderScreen(
            title: 'Document Detail',
            description:
                'Viewer for "$documentId"${page != null ? " (page $page)" : ""}${highlight != null ? " [highlight: $highlight]" : ""} arrives in Phase 2.',
            icon: Icons.description_outlined,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.documentChat,
        name: 'documentChat',
        builder: (context, state) {
          final documentId = state.pathParameters['documentId'] ?? '';
          return PhasePlaceholderScreen(
            title: 'AI Assistant',
            description:
                'Grounded policy Q&A with clickable citations for "$documentId" arrives in Phase 2.',
            icon: Icons.forum_outlined,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.settings,
        name: 'settings',
        builder: (context, state) => const PhasePlaceholderScreen(
          title: 'Settings',
          description:
              'Theme controls, storage stats, sync status, and Firebase mode arrive in Phase 4.',
          icon: Icons.settings_outlined,
        ),
      ),
    ],
  );
});
