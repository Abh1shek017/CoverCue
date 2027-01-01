import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/covercue_card.dart';
import '../data/sync_coordinator.dart';

/// Compact banner shown only when queued/failed sync operations exist or while
/// syncing. Stays completely hidden when the queue is empty.
class SyncStatusBanner extends ConsumerWidget {
  const SyncStatusBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final syncState = ref.watch(syncCoordinatorProvider);
    final showSyncing = syncState.isSyncing && syncState.pendingCount > 0;
    if (!showSyncing && !syncState.hasPendingWork) {
      return const SizedBox.shrink();
    }

    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    final String title;
    final String subtitle;
    final Color accent;
    final IconData icon;

    String describePending() {
      final parts = <String>[];
      if (syncState.pendingQuestionCount > 0) {
        final q = syncState.pendingQuestionCount;
        parts.add('$q offline question${q == 1 ? '' : 's'}');
      }
      if (syncState.pendingBackupCount > 0) {
        final b = syncState.pendingBackupCount;
        parts.add('$b cloud backup${b == 1 ? '' : 's'}');
      }
      return parts.isEmpty ? '${syncState.pendingCount} pending' : parts.join(' · ');
    }

    if (showSyncing) {
      title = syncState.pendingQuestionCount > 0
          ? 'Sending queued question...'
          : 'Backing up to cloud...';
      subtitle = describePending();
      accent = colors.secondary;
      icon = Icons.sync_rounded;
    } else if (syncState.failedCount > 0) {
      title =
          '${syncState.failedCount} item${syncState.failedCount == 1 ? '' : 's'} need retry';
      subtitle = syncState.lastError ?? 'Data is saved locally. Tap Retry or Cancel.';
      accent = colors.danger;
      icon = Icons.sync_problem_rounded;
    } else {
      title = syncState.isOffline
          ? 'Waiting for connection'
          : 'Pending sync';
      subtitle = '${describePending()} · saved locally';
      accent = colors.warning;
      icon = Icons.cloud_queue_rounded;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.pagePadding,
        vertical: AppSpacing.xs,
      ),
      child: CoverCueCard(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        borderColor: accent.withValues(alpha: 0.4),
        child: Row(
          children: [
            if (syncState.isSyncing)
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: accent,
                ),
              )
            else
              Icon(icon, size: 20, color: accent),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: textTheme.labelMedium?.copyWith(color: accent)),
                  Text(
                    subtitle,
                    style: textTheme.labelSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            if (!syncState.isSyncing)
              TextButton(
                onPressed: () => ref
                    .read(syncCoordinatorProvider.notifier)
                    .triggerSync(manual: true),
                style: TextButton.styleFrom(
                  minimumSize: Size.zero,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(syncState.failedCount > 0 ? 'Retry' : 'Sync'),
              ),
            TextButton(
              onPressed: () =>
                  ref.read(syncCoordinatorProvider.notifier).cancelSync(),
              style: TextButton.styleFrom(
                foregroundColor: colors.danger,
                minimumSize: Size.zero,
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 6,
                ),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
  }
}
