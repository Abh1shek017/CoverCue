import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/widgets/covercue_backdrop.dart';
import '../../../core/widgets/covercue_card.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/models/enums.dart';
import '../../offline/data/sync_coordinator.dart';
import '../../offline/presentation/sync_status_banner.dart';
import '../../scanner/application/document_processing_controller.dart';
import '../application/chat_controller.dart';
import '../domain/models/chat_models.dart';
import 'source_references_sheet.dart';

/// Screen 7: Document-scoped AI Assistant chat with verified citations,
/// suggested questions, post-answer copy + follow-up chips, auto-scroll to
/// latest message on open, and a scroll-to-bottom button when scrolled up.
class AiAssistantScreen extends ConsumerStatefulWidget {
  const AiAssistantScreen({
    required this.documentId,
    super.key,
  });

  final String documentId;

  @override
  ConsumerState<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends ConsumerState<AiAssistantScreen> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();
  bool _showScrollToBottom = false;
  bool _didInitialScroll = false;

  static const List<String> _suggestedQuestions = [
    'What is the total sum insured or coverage limit?',
    'List the key exclusions mentioned in this policy.',
    'When does this policy expire or renew?',
    'How do I file a claim under this policy?',
  ];

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    Future.microtask(() {
      if (!mounted) return;
      ref
          .read(chatControllerProvider.notifier)
          .loadForDocument(widget.documentId);
      _jumpToBottomSoon();
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final distanceFromBottom =
        _scrollController.position.maxScrollExtent - _scrollController.offset;
    final shouldShow = distanceFromBottom > 140;
    if (shouldShow != _showScrollToBottom) {
      setState(() => _showScrollToBottom = shouldShow);
    }
  }

  void _jumpToBottomSoon() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      _didInitialScroll = true;
    });
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _inputController.text).trim();
    if (text.isEmpty) return;
    _inputController.clear();

    await ref.read(chatControllerProvider.notifier).askQuestion(
          documentId: widget.documentId,
          rawQuestion: text,
        );
    final sync = ref.read(syncCoordinatorProvider.notifier);
    sync.refreshCounts();
    sync.triggerSync();

    if (!mounted) return;
    Future.delayed(const Duration(milliseconds: 120), _scrollToBottom);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final doc =
        ref.watch(documentRepositoryProvider).getDocument(widget.documentId);
    final chatState = ref.watch(chatControllerProvider)[widget.documentId];
    final isOnline = ref.watch(networkStatusProvider).value ?? false;

    final messages = chatState?.messages ?? const <ChatMessage>[];
    final isSending = chatState?.isSending ?? false;

    if (!_didInitialScroll && messages.isNotEmpty) {
      _jumpToBottomSoon();
    }

    if (doc == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('AI Assistant')),
        body: CoverCueBackdrop(
          child: EmptyStateView(
            icon: Icons.forum_outlined,
            title: 'No document loaded',
            message:
                'Scan and process a policy document first to ask grounded questions about it.',
            actionLabel: 'Scan Document',
            onAction: () => context.pushReplacement(AppRoutes.scan),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          doc.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'Open document',
            onPressed: () => context.push(
              AppRoutes.documentDetailPath(widget.documentId),
            ),
            icon: const Icon(Icons.description_outlined),
          ),
        ],
      ),
      body: CoverCueBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              if (!isOnline)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.pagePadding,
                    vertical: AppSpacing.xs,
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: StatusBadge(
                      label: 'Waiting for connection',
                      tone: StatusBadgeTone.warning,
                      icon: Icons.wifi_off_rounded,
                    ),
                  ),
                ),
              const SyncStatusBanner(),
              Expanded(
                child: messages.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(AppSpacing.pagePadding),
                        children: [
                          CoverCueCard(
                            variant: CoverCueCardVariant.heroSlab,
                            padding: const EdgeInsets.all(AppSpacing.xl),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Ask anything about this policy',
                                  style: textTheme.titleLarge?.copyWith(
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.xs),
                                Text(
                                  'Every answer is verified against your scanned passages with clickable citations.',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.84),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Text(
                            'Suggested questions',
                            style: textTheme.labelMedium,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          for (final q in _suggestedQuestions) ...[
                            CoverCueCard(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              onTap: () => _send(q),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(q, style: textTheme.bodyMedium),
                                  ),
                                  Icon(
                                    Icons.north_east_rounded,
                                    size: 16,
                                    color: colors.secondary,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                          ],
                        ],
                      )
                    : Stack(
                        children: [
                          ListView.separated(
                            controller: _scrollController,
                            padding:
                                const EdgeInsets.all(AppSpacing.pagePadding),
                            itemCount: messages.length + (isSending ? 1 : 0),
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: AppSpacing.md),
                            itemBuilder: (context, index) {
                              if (index == messages.length) {
                                return const _ThinkingBubble();
                              }
                              final message = messages[index];
                              final isLatestAssistant =
                                  message.role == ChatRole.assistant &&
                                      index == messages.length - 1;
                              return _MessageBubble(
                                message: message,
                                showFollowUps: isLatestAssistant && !isSending,
                                onSelectFollowUp: _send,
                                onRetry: () => ref
                                    .read(chatControllerProvider.notifier)
                                    .retryMessage(
                                      documentId: widget.documentId,
                                      failedMessage: message,
                                    ),
                              );
                            },
                          ),
                          if (_showScrollToBottom)
                            Positioned(
                              right: AppSpacing.pagePadding,
                              bottom: AppSpacing.sm,
                              child: Material(
                                color: colors.buttonBackground,
                                shape: const CircleBorder(),
                                elevation: 3,
                                child: InkWell(
                                  customBorder: const CircleBorder(),
                                  onTap: _scrollToBottom,
                                  child: Tooltip(
                                    message: 'Scroll to latest',
                                    child: SizedBox(
                                      width: 40,
                                      height: 40,
                                      child: Icon(
                                        Icons.arrow_downward_rounded,
                                        size: 20,
                                        color: colors.buttonForeground,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.pagePadding),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _inputController,
                        textInputAction: TextInputAction.send,
                        minLines: 1,
                        maxLines: 3,
                        onSubmitted: (_) => _send(),
                        decoration: const InputDecoration(
                          hintText: 'Ask a question about this policy...',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    IconButton.filled(
                      onPressed: isSending ? null : () => _send(),
                      style: IconButton.styleFrom(
                        backgroundColor: colors.buttonBackground,
                        foregroundColor: colors.buttonForeground,
                        minimumSize: const Size(52, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.arrow_upward_rounded),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.onRetry,
    this.showFollowUps = false,
    this.onSelectFollowUp,
  });

  final ChatMessage message;
  final VoidCallback onRetry;
  final bool showFollowUps;
  final ValueChanged<String>? onSelectFollowUp;

  String _formatCopyText() {
    if (message.sources.isEmpty) return message.content;
    final src = message.sources.first;
    return '${message.content}\n\nSource: ${src.documentTitle}, Page ${src.pageNumber}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final isUser = message.role == ChatRole.user;

    if (isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.buttonBackground,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    message.content,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.buttonForeground,
                    ),
                  ),
                  if (message.status == ChatMessageStatus.queuedOffline) ...[
                    const SizedBox(height: 6),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.schedule_rounded,
                          size: 13,
                          color: colors.secondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Waiting for connection',
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.secondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: CoverCueCard(
          borderColor: message.status == ChatMessageStatus.failed
              ? colors.warning.withValues(alpha: 0.45)
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(message.content, style: textTheme.bodyMedium),
              if (message.evidenceNote != null &&
                  message.evidenceNote!.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  message.evidenceNote!,
                  style: textTheme.bodySmall,
                ),
              ],
              if (message.sources.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Text(
                      'Sources (${message.sources.length})',
                      style: textTheme.labelMedium,
                    ),
                    const Spacer(),
                    if (message.sources.length > 1)
                      TextButton(
                        onPressed: () => showSourceReferencesSheet(
                          context,
                          references: message.sources,
                        ),
                        child: const Text('View all'),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xs),
                SourceReferenceCard(reference: message.sources.first),
              ],
              if (message.status == ChatMessageStatus.completed) ...[
                const SizedBox(height: AppSpacing.xs),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () {
                        Clipboard.setData(
                          ClipboardData(text: _formatCopyText()),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Answer copied to clipboard.'),
                          ),
                        );
                      },
                      style: TextButton.styleFrom(
                        minimumSize: Size.zero,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        foregroundColor: colors.textMuted,
                      ),
                      icon: const Icon(Icons.copy_rounded, size: 15),
                      label: const Text('Copy'),
                    ),
                  ],
                ),
              ],
              if (showFollowUps && message.followUpQuestions.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final q in message.followUpQuestions)
                      ActionChip(
                        label: Text(
                          q,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        backgroundColor:
                            colors.highlight.withValues(alpha: 0.35),
                        side: BorderSide(
                          color: colors.secondary.withValues(alpha: 0.4),
                        ),
                        labelStyle: textTheme.labelSmall?.copyWith(
                          color: colors.textPrimary,
                        ),
                        onPressed: onSelectFollowUp == null
                            ? null
                            : () => onSelectFollowUp!(q),
                      ),
                  ],
                ),
              ],
              if (message.status == ChatMessageStatus.failed) ...[
                if (message.errorMessage != null &&
                    message.errorMessage!.isNotEmpty &&
                    message.errorMessage != message.content) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    message.errorMessage!,
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.danger,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm),
                TextButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Retry'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ThinkingBubble extends StatelessWidget {
  const _ThinkingBubble();

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Align(
      alignment: Alignment.centerLeft,
      child: CoverCueCard(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: colors.secondary,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'Checking scanned passages...',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
