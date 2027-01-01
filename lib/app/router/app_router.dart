import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/phase_placeholder_screen.dart';
import '../../features/ai_assistant/presentation/ai_assistant_screen.dart';
import '../../features/documents/presentation/document_detail_screen.dart';
import '../../features/scanner/presentation/document_processing_screen.dart';
import '../../features/scanner/presentation/scanner_screen.dart';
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
        builder: (context, state) => const ScannerScreen(),
      ),
      GoRoute(
        path: AppRoutes.processing,
        name: 'processing',
        builder: (context, state) {
          final documentId = state.pathParameters['documentId'] ?? '';
          return DocumentProcessingScreen(documentId: documentId);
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
          final pageParam = state.uri.queryParameters['page'];
          final highlight = state.uri.queryParameters['highlight'];
          return DocumentDetailScreen(
            documentId: documentId,
            initialPage: pageParam == null ? null : int.tryParse(pageParam),
            highlightChunkId: highlight,
          );
        },
      ),
      GoRoute(
        path: AppRoutes.documentChat,
        name: 'documentChat',
        builder: (context, state) {
          final documentId = state.pathParameters['documentId'] ?? '';
          return AiAssistantScreen(documentId: documentId);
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
