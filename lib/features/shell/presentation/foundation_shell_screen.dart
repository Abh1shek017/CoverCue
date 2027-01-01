import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/widgets/covercue_button.dart';
import '../../../core/widgets/covercue_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/models/enums.dart';
import '../../scanner/application/document_processing_controller.dart';

/// Phase 1 foundation shell showcasing Espresso & Warm Gold theming,
/// translucent gradient card slabs, offline fonts, Hive CE status,
/// connectivity state, Firebase Local Demo Mode, and GoRouter routes.
class FoundationShellScreen extends ConsumerWidget {
  const FoundationShellScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final themeMode = ref.watch(themeModeProvider);
    final networkAsync = ref.watch(networkStatusProvider);
    final storage = ref.watch(localStorageServiceProvider);
    final firebase = ref.watch(firebaseBootstrapProvider);
    final recentDocs = storage.isInitialized
        ? ref.watch(documentRepositoryProvider).getAllDocuments()
        : const [];

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isOnline = networkAsync.value ?? false;

    return Scaffold(
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? [
                    colors.background,
                    const Color(0xFF1D1612),
                    const Color(0xFF231A12),
                  ]
                : [
                    colors.background,
                    const Color(0xFFF6EFE2),
                    const Color(0xFFFBF8F2),
                  ],
          ),
        ),
        child: Stack(
          children: [
            // Soft ambient warm-gold glow behind translucent card slabs
            Positioned(
              top: -80,
              right: -60,
              child: IgnorePointer(
                child: Container(
                  width: 240,
                  height: 240,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        colors.highlight.withValues(alpha: isDark ? 0.24 : 0.65),
                        colors.highlight.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 60,
              left: -90,
              child: IgnorePointer(
                child: Container(
                  width: 260,
                  height: 260,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        colors.secondary.withValues(alpha: isDark ? 0.14 : 0.12),
                        colors.secondary.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.pagePadding,
                  vertical: AppSpacing.lg,
                ),
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF2B211E)
                              : colors.primary,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: colors.secondary.withValues(alpha: 0.35),
                            width: 1,
                          ),
                        ),
                        child: Icon(
                          Icons.folder_copy_outlined,
                          color: isDark ? colors.primary : colors.highlight,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppConstants.appName,
                              style: textTheme.headlineSmall,
                            ),
                            if (AppConstants.appTagline.isNotEmpty)
                              Text(
                                AppConstants.appTagline,
                                style: textTheme.bodySmall,
                              ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: isDark
                            ? 'Switch to Light theme'
                            : 'Switch to Dark theme',
                        onPressed: () {
                          ref.read(themeModeProvider.notifier).setThemeMode(
                                isDark ? ThemeMode.light : ThemeMode.dark,
                              );
                        },
                        icon: Icon(
                          isDark
                              ? Icons.light_mode_outlined
                              : Icons.dark_mode_outlined,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Settings',
                        onPressed: () => context.push(AppRoutes.settings),
                        icon: const Icon(Icons.settings_outlined),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      StatusBadge(
                        label: isOnline ? 'Online' : 'Offline',
                        tone: isOnline
                            ? StatusBadgeTone.success
                            : StatusBadgeTone.warning,
                        icon: isOnline
                            ? Icons.wifi_rounded
                            : Icons.wifi_off_rounded,
                      ),
                      StatusBadge(
                        label: firebase.statusLabel,
                        tone: firebase.isConfigured
                            ? StatusBadgeTone.success
                            : StatusBadgeTone.info,
                        icon: firebase.isConfigured
                            ? Icons.cloud_done_outlined
                            : Icons.cloud_off_outlined,
                      ),
                      StatusBadge(
                        label: storage.isInitialized
                            ? 'Local DB Ready'
                            : 'Memory Shell',
                        tone: storage.isInitialized
                            ? StatusBadgeTone.success
                            : StatusBadgeTone.neutral,
                        icon: Icons.storage_rounded,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  CoverCueCard(
                    variant: CoverCueCardVariant.heroSlab,
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: colors.highlight.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: colors.secondary.withValues(alpha: 0.45),
                              width: 1,
                            ),
                          ),
                          child: Text(
                            'Phase 1 Foundation',
                            style: textTheme.labelMedium?.copyWith(
                              color: const Color(0xFFF6E6B8),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Scan & query policies',
                          style: textTheme.headlineMedium?.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Capture multi-page policy documents offline with ML Kit OCR, index passages locally, and verify every AI answer with page highlights.',
                          style: textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.84),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        FilledButton.icon(
                          onPressed: () => context.push(AppRoutes.scan),
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF1E1A18),
                          ),
                          icon: const Icon(Icons.document_scanner_outlined),
                          label: const Text('Scan Document'),
                        ),
                      ],
                    ),
                  ),
                  if (recentDocs.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xl),
                    SectionHeader(
                      title: 'Recent Documents (${recentDocs.length})',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    for (final doc in recentDocs.take(5)) ...[
                      CoverCueCard(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        onTap: () => context.push(
                          doc.processingStatus == ProcessingStatus.ready
                              ? AppRoutes.documentDetailPath(doc.id)
                              : AppRoutes.processingPath(doc.id),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: colors.highlight.withValues(alpha: 0.6),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.description_outlined,
                                color: Color(0xFF1E1A18),
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    doc.title,
                                    style: textTheme.titleSmall,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${doc.documentType.label} · ${doc.pageCount} page${doc.pageCount == 1 ? '' : 's'}',
                                    style: textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            StatusBadge(
                              label: doc.processingStatus.label,
                              tone: doc.processingStatus ==
                                      ProcessingStatus.ready
                                  ? StatusBadgeTone.success
                                  : (doc.processingStatus ==
                                          ProcessingStatus.failed
                                      ? StatusBadgeTone.danger
                                      : StatusBadgeTone.warning),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                  ],
                  const SizedBox(height: AppSpacing.xl),
                  const SectionHeader(title: 'Runtime Status'),
                  const SizedBox(height: AppSpacing.sm),
                  CoverCueCard(
                    child: Column(
                      children: [
                        _StatusRow(
                          icon: Icons.palette_outlined,
                          title: 'Theme Mode',
                          value: switch (themeMode) {
                            ThemeMode.light => 'Light · Espresso & Gold',
                            ThemeMode.dark => 'Dark · Espresso & Gold',
                            ThemeMode.system => 'System',
                          },
                        ),
                        const Divider(height: AppSpacing.xl),
                        _StatusRow(
                          icon: Icons.inventory_2_outlined,
                          title: 'Hive CE Boxes',
                          value: storage.isInitialized
                              ? '${AppConstants.allBoxes.length} open'
                              : 'Not initialized',
                        ),
                        const Divider(height: AppSpacing.xl),
                        _StatusRow(
                          icon: Icons.shield_outlined,
                          title: 'Firebase',
                          value: firebase.isConfigured
                              ? (firebase.projectId ?? 'Connected')
                              : 'Local Demo Mode',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  const SectionHeader(title: 'Planned Routes'),
                  const SizedBox(height: AppSpacing.sm),
                  CoverCueCard(
                    child: Column(
                      children: [
                        CoverCueButton(
                          label: 'Documents Library',
                          icon: Icons.folder_outlined,
                          variant: CoverCueButtonVariant.secondary,
                          onPressed: () => context.push(AppRoutes.documents),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        CoverCueButton(
                          label: 'Document Detail Preview',
                          icon: Icons.description_outlined,
                          variant: CoverCueButtonVariant.secondary,
                          onPressed: () => context.push(
                            AppRoutes.documentDetailPath(
                              'demo-policy',
                              page: 2,
                              highlightChunkId: 'chunk-1',
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        CoverCueButton(
                          label: 'AI Assistant Preview',
                          icon: Icons.forum_outlined,
                          variant: CoverCueButtonVariant.secondary,
                          onPressed: () => context.push(
                            AppRoutes.documentChatPath('demo-policy'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.icon,
    required this.title,
    required this.value,
  });

  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      children: [
        Icon(icon, size: 20, color: colors.secondary),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(title, style: textTheme.bodyMedium),
        ),
        Text(
          value,
          style: textTheme.titleSmall?.copyWith(color: colors.textMuted),
        ),
      ],
    );
  }
}
