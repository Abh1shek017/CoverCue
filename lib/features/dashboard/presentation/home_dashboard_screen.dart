import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/widgets/covercue_backdrop.dart';
import '../../../core/widgets/covercue_card.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/models/enums.dart';
import '../../documents/application/documents_controller.dart';
import '../../documents/domain/models/document_models.dart';
import '../../offline/data/sync_coordinator.dart';
import '../../offline/presentation/sync_status_banner.dart';

/// Screen 2: Home Dashboard with greeting, scan hero slab, quick actions,
/// and recent documents (thumbnails + status badges + delete).
class HomeDashboardScreen extends ConsumerStatefulWidget {
  const HomeDashboardScreen({super.key});

  @override
  ConsumerState<HomeDashboardScreen> createState() =>
      _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends ConsumerState<HomeDashboardScreen> {
  bool _loadingDemo = false;

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Future<void> _confirmDeleteDocument(DocumentRecord doc) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete document?'),
        content: Text(
          'This removes "${doc.title}", its local page images, extracted text, chat history, and any queued sync items.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Delete',
              style: TextStyle(color: ctx.appColors.danger),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(documentsListProvider.notifier).deleteDocument(doc.id);
    }
  }

  Future<void> _loadDemo() async {
    setState(() => _loadingDemo = true);
    try {
      await ref.read(documentsListProvider.notifier).loadDemoPolicy();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Loaded fictional sample policy (COVERCUE-DEMO-001).'),
        ),
      );
    } finally {
      if (mounted) setState(() => _loadingDemo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isOnline = ref.watch(networkStatusProvider).value ?? false;
    final docs = ref.watch(documentsListProvider);
    final latestReadyDoc = docs
        .where((d) => d.processingStatus == ProcessingStatus.ready)
        .firstOrNull;

    return Scaffold(
      body: CoverCueBackdrop(
        child: SafeArea(
          child: RefreshIndicator(
            onRefresh: () async {
              ref.read(documentsListProvider.notifier).refresh();
              await ref.read(syncCoordinatorProvider.notifier).triggerSync();
            },
            child: ListView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.pagePadding,
                vertical: AppSpacing.lg,
              ),
              children: [
                // Header
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(
                        'assets/icon/covercue_mark.png',
                        width: 42,
                        height: 42,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppConstants.appName,
                            style: textTheme.titleLarge,
                          ),
                          Text(
                            _greeting(),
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
                const SizedBox(height: AppSpacing.md),
                // Connection status pill
                Align(
                  alignment: Alignment.centerLeft,
                  child: StatusBadge(
                    label: isOnline ? 'Online' : 'Offline · Saving locally',
                    tone: isOnline
                        ? StatusBadgeTone.success
                        : StatusBadgeTone.warning,
                    icon: isOnline
                        ? Icons.wifi_rounded
                        : Icons.wifi_off_rounded,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                const SyncStatusBanner(),
                const SizedBox(height: AppSpacing.md),
                // Hero Scan Card Slab
                CoverCueCard(
                  variant: CoverCueCardVariant.heroSlab,
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Scan & query policies',
                        style: textTheme.headlineMedium?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'Capture paper policy pages offline, extract text with highlights, and ask verified AI questions.',
                        style: textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.84),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      FilledButton.icon(
                        onPressed: () async {
                          await context.push(AppRoutes.scan);
                          ref.read(documentsListProvider.notifier).refresh();
                        },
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
                const SizedBox(height: AppSpacing.lg),
                // Quick actions
                Row(
                  children: [
                    Expanded(
                      child: _QuickActionTile(
                        icon: Icons.folder_outlined,
                        label: 'View all',
                        onTap: () => context.push(AppRoutes.documents),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: _QuickActionTile(
                        icon: latestReadyDoc != null
                            ? Icons.forum_outlined
                            : Icons.auto_stories_outlined,
                        label: latestReadyDoc != null
                            ? 'Continue chat'
                            : (_loadingDemo ? 'Loading...' : 'Sample policy'),
                        onTap: latestReadyDoc != null
                            ? () => context.push(
                                  AppRoutes.documentChatPath(latestReadyDoc.id),
                                )
                            : (_loadingDemo ? null : _loadDemo),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xl),
                SectionHeader(
                  title: 'Recent Documents',
                  actionLabel: docs.isNotEmpty ? 'View all' : null,
                  onAction: docs.isNotEmpty
                      ? () => context.push(AppRoutes.documents)
                      : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                if (docs.isEmpty)
                  CoverCueCard(
                    child: EmptyStateView(
                      icon: Icons.description_outlined,
                      title: 'No policies scanned yet',
                      message:
                          'Scan your first paper policy or load a fictional demo policy to try page viewing and highlights.',
                      actionLabel:
                          _loadingDemo ? 'Loading sample...' : 'Load Sample Policy',
                      onAction: _loadingDemo ? null : _loadDemo,
                    ),
                  )
                else
                  for (final doc in docs.take(5)) ...[
                    DocumentListCard(
                      document: doc,
                      onTap: () async {
                        await context.push(
                          doc.processingStatus == ProcessingStatus.ready
                              ? AppRoutes.documentDetailPath(doc.id)
                              : AppRoutes.processingPath(doc.id),
                        );
                        ref.read(documentsListProvider.notifier).refresh();
                      },
                      trailing: IconButton(
                        tooltip: 'Delete document',
                        onPressed: () => _confirmDeleteDocument(doc),
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: colors.textMuted,
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class DocumentListCard extends StatelessWidget {
  const DocumentListCard({
    required this.document,
    required this.onTap,
    super.key,
    this.trailing,
  });

  final DocumentRecord document;
  final VoidCallback onTap;
  final Widget? trailing;

  String _formatDate(DateTime dt) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final thumbPath = document.thumbnailPath ?? document.filePath;
    final thumbFile = File(thumbPath);

    return CoverCueCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: onTap,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 48,
              height: 60,
              decoration: BoxDecoration(
                color: colors.highlight.withValues(alpha: 0.45),
                border: Border.all(color: colors.border),
                borderRadius: BorderRadius.circular(10),
              ),
              child: thumbPath.isNotEmpty && thumbFile.existsSync()
                  ? Image.file(thumbFile, fit: BoxFit.cover)
                  : Icon(
                      Icons.description_outlined,
                      color: colors.primary,
                      size: 22,
                    ),
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  document.title,
                  style: textTheme.titleSmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  '${document.documentType.label} · ${document.pageCount}p · ${_formatDate(document.updatedAt)}',
                  style: textTheme.bodySmall,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (document.isDemoData)
                      const StatusBadge(
                        label: 'DEMO DATA',
                        tone: StatusBadgeTone.warning,
                      ),
                    StatusBadge(
                      label: document.processingStatus == ProcessingStatus.ready
                          ? document.syncStatus.label
                          : document.processingStatus.label,
                      tone: document.processingStatus == ProcessingStatus.failed
                          ? StatusBadgeTone.danger
                          : (document.syncStatus == SyncStatus.synced
                              ? StatusBadgeTone.success
                              : (document.processingStatus ==
                                      ProcessingStatus.ready
                                  ? StatusBadgeTone.neutral
                                  : StatusBadgeTone.warning)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          trailing ??
              Icon(
                Icons.chevron_right_rounded,
                color: colors.textMuted,
              ),
        ],
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return CoverCueCard(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md,
      ),
      onTap: onTap,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18, color: colors.secondary),
          const SizedBox(width: AppSpacing.sm),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ],
      ),
    );
  }
}
