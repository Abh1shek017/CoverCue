import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/core_providers.dart';
import '../../features/ai_assistant/presentation/ai_assistant_screen.dart';
import '../../features/dashboard/presentation/home_dashboard_screen.dart';
import '../../features/documents/presentation/document_detail_screen.dart';
import '../../features/documents/presentation/documents_library_screen.dart';
import '../../features/onboarding/presentation/onboarding_screen.dart';
import '../../features/scanner/presentation/document_processing_screen.dart';
import '../../features/scanner/presentation/scanner_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import 'app_routes.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final storage = ref.read(localStorageServiceProvider);
  final shouldShowOnboarding =
      storage.isInitialized && !storage.hasSeenOnboarding;

  return GoRouter(
    initialLocation:
        shouldShowOnboarding ? AppRoutes.onboarding : AppRoutes.dashboard,
    routes: [
      GoRoute(
        path: AppRoutes.onboarding,
        name: 'onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: AppRoutes.dashboard,
        name: 'dashboard',
        builder: (context, state) => const HomeDashboardScreen(),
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
        builder: (context, state) => const DocumentsLibraryScreen(),
      ),
      GoRoute(
        path: AppRoutes.documentDetail,
        name: 'documentDetail',
        builder: (context, state) {
          final documentId = state.pathParameters['documentId'] ?? '';
          final pageParam = state.uri.queryParameters['page'];
          final highlight = state.uri.queryParameters['highlight'];
          final quote = state.uri.queryParameters['quote'];
          return DocumentDetailScreen(
            documentId: documentId,
            initialPage: pageParam == null ? null : int.tryParse(pageParam),
            highlightChunkId: highlight,
            highlightQuote: quote,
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
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
});
