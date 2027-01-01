import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/covercue_backdrop.dart';
import '../../../core/widgets/covercue_button.dart';
import '../../../core/widgets/covercue_card.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/models/enums.dart';
import '../application/document_processing_controller.dart';

/// Screen 4: Live 5-stage document processing view wired to real pipeline
/// state (Capture → Optimize → OCR → Index → Ready) with retry recovery.
class DocumentProcessingScreen extends ConsumerStatefulWidget {
  const DocumentProcessingScreen({
    required this.documentId,
    super.key,
  });

  final String documentId;

  @override
  ConsumerState<DocumentProcessingScreen> createState() =>
      _DocumentProcessingScreenState();
}

class _DocumentProcessingScreenState
    extends ConsumerState<DocumentProcessingScreen> {
  static const List<(ProcessingStatus, String, String)> _stages = [
    (
      ProcessingStatus.captured,
      'Document captured',
      'Scanned pages registered locally.',
    ),
    (
      ProcessingStatus.optimizing,
      'Image optimized',
      'Saved page media & generated thumbnails.',
    ),
    (
      ProcessingStatus.extractingText,
      'OCR text extraction',
      'On-device text & bounding boxes extracted offline.',
    ),
    (
      ProcessingStatus.indexing,
      'Document indexing',
      'Split into searchable policy passages.',
    ),
    (
      ProcessingStatus.ready,
      'Ready for AI questions',
      'Ask questions grounded in every page.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      ref
          .read(documentProcessingControllerProvider.notifier)
          .runPipeline(widget.documentId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final map = ref.watch(documentProcessingControllerProvider);
    final pState = map[widget.documentId];
    final doc = ref.read(documentRepositoryProvider).getDocument(widget.documentId);

    final isReady = pState?.isReady ?? doc?.processingStatus == ProcessingStatus.ready;
    final isFailed = pState?.isFailed ?? false;
    final activeStage = pState?.currentStage ?? ProcessingStatus.captured;
    final completed = pState?.completedStages ?? const <ProcessingStatus>{};

    return Scaffold(
      appBar: AppBar(title: const Text('Processing Document')),
      body: CoverCueBackdrop(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.pagePadding),
            children: [
              CoverCueCard(
                variant: CoverCueCardVariant.heroSlab,
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StatusBadge(
                      label: isReady
                          ? 'Ready'
                          : (isFailed ? 'Needs Retry' : 'Processing offline'),
                      tone: isReady
                          ? StatusBadgeTone.success
                          : (isFailed
                              ? StatusBadgeTone.danger
                              : StatusBadgeTone.warning),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      doc?.title ?? 'Scanned Document',
                      style: textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      isReady
                          ? '${pState?.totalPages ?? doc?.pageCount ?? 0} page(s) indexed into ${pState?.chunkCount ?? 0} searchable passages.'
                          : (isFailed
                              ? 'Stopped at ${pState?.failedStage?.label ?? "processing"}. Your captured pages are safely stored locally.'
                              : 'Running locally on your device — no internet required.'),
                      style: textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.84),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              CoverCueCard(
                child: Column(
                  children: [
                    for (var i = 0; i < _stages.length; i++) ...[
                      _StageRow(
                        title: _stages[i].$2,
                        subtitle: _stages[i].$3,
                        isCompleted:
                            completed.contains(_stages[i].$1) || isReady,
                        isActive: !isReady &&
                            !isFailed &&
                            activeStage == _stages[i].$1,
                        isFailed:
                            isFailed && pState?.failedStage == _stages[i].$1,
                        progressLabel: activeStage == _stages[i].$1 &&
                                (pState?.totalPages ?? 0) > 0 &&
                                (_stages[i].$1 == ProcessingStatus.optimizing ||
                                    _stages[i].$1 ==
                                        ProcessingStatus.extractingText)
                            ? '${pState!.processedPages}/${pState.totalPages}'
                            : null,
                      ),
                      if (i < _stages.length - 1)
                        const Divider(height: AppSpacing.xl),
                    ],
                  ],
                ),
              ),
              if (isFailed && pState?.errorMessage != null) ...[
                const SizedBox(height: AppSpacing.lg),
                CoverCueCard(
                  borderColor: colors.danger.withValues(alpha: 0.4),
                  backgroundColor: colors.danger.withValues(alpha: 0.08),
                  child: Text(
                    pState!.errorMessage!,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                CoverCueButton(
                  label: 'Retry from Failed Stage',
                  icon: Icons.refresh_rounded,
                  onPressed: () => ref
                      .read(documentProcessingControllerProvider.notifier)
                      .runPipeline(widget.documentId),
                ),
              ],
              if (isReady) ...[
                const SizedBox(height: AppSpacing.xl),
                CoverCueButton(
                  label: 'Ask CoverCue about this document',
                  icon: Icons.forum_outlined,
                  onPressed: () => context.pushReplacement(
                    AppRoutes.documentChatPath(widget.documentId),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                CoverCueButton(
                  label: 'Open Document Viewer',
                  icon: Icons.description_outlined,
                  variant: CoverCueButtonVariant.secondary,
                  onPressed: () => context.pushReplacement(
                    AppRoutes.documentDetailPath(widget.documentId),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StageRow extends StatelessWidget {
  const _StageRow({
    required this.title,
    required this.subtitle,
    required this.isCompleted,
    required this.isActive,
    required this.isFailed,
    this.progressLabel,
  });

  final String title;
  final String subtitle;
  final bool isCompleted;
  final bool isActive;
  final bool isFailed;
  final String? progressLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    Widget leading;
    if (isCompleted) {
      leading = Icon(Icons.check_circle_rounded, color: colors.success, size: 22);
    } else if (isFailed) {
      leading = Icon(Icons.error_rounded, color: colors.danger, size: 22);
    } else if (isActive) {
      leading = SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2.2,
          color: colors.secondary,
        ),
      );
    } else {
      leading = Icon(
        Icons.radio_button_unchecked_rounded,
        color: colors.border,
        size: 22,
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: leading,
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: textTheme.titleSmall?.copyWith(
                        color: isActive || isCompleted || isFailed
                            ? colors.textPrimary
                            : colors.textMuted,
                      ),
                    ),
                  ),
                  if (progressLabel != null)
                    Text(
                      progressLabel!,
                      style: textTheme.labelMedium?.copyWith(
                        color: colors.secondary,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 2),
              Text(subtitle, style: textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
