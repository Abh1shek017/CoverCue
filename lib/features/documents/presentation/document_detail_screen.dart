import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/covercue_backdrop.dart';
import '../../../core/widgets/covercue_button.dart';
import '../../../core/widgets/covercue_card.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/models/enums.dart';
import '../../scanner/application/document_processing_controller.dart';
import '../application/documents_controller.dart';
import '../domain/models/document_models.dart';

/// Matches a cited quote against individual OCR lines so highlights hug the
/// exact supporting line(s) instead of stretching over blank space or footers.
List<List<double>> resolveHighlightBoxes({
  required DocumentPage page,
  TextChunk? chunk,
  String? quote,
}) {
  String normalize(String input) => input
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  final target = normalize(quote ?? '');
  if (target.isNotEmpty && page.ocrBlocks.isNotEmpty) {
    final targetTokens = target
        .split(' ')
        .where((t) => t.length >= 2)
        .toSet();
    final matched = <List<double>>[];

    for (final line in page.ocrBlocks) {
      if (line.boundingBox.length != 4) continue;
      final normLine = normalize(line.text);
      if (normLine.isEmpty) continue;

      final exactContains =
          normLine.length >= 6 && (target.contains(normLine) || normLine.contains(target));
      var tokenOverlap = 0.0;
      if (!exactContains && targetTokens.isNotEmpty) {
        final lineTokens =
            normLine.split(' ').where((t) => t.length >= 2).toSet();
        if (lineTokens.isNotEmpty) {
          final hits = lineTokens.where(targetTokens.contains).length;
          tokenOverlap = hits / lineTokens.length;
        }
      }

      if (exactContains || tokenOverlap >= 0.65) {
        // Optional guard: if a chunk exists, prefer lines inside that chunk's span.
        matched.add(line.boundingBox);
      }
    }

    if (matched.isNotEmpty) {
      return matched;
    }
  }

  final fallback = chunk?.boundingBox;
  if (fallback != null && fallback.length == 4) {
    return [fallback];
  }
  return const [];
}

/// Screen 6: Document Detail viewer with `InteractiveViewer` pinch-to-zoom,
/// smooth page switcher, metadata panel, extracted text tab with copy, and
/// pulsing normalized bounding-box highlight overlay for citation jumps.
class DocumentDetailScreen extends ConsumerStatefulWidget {
  const DocumentDetailScreen({
    required this.documentId,
    this.initialPage,
    this.highlightChunkId,
    this.highlightQuote,
    super.key,
  });

  final String documentId;
  final int? initialPage;
  final String? highlightChunkId;
  final String? highlightQuote;

  @override
  ConsumerState<DocumentDetailScreen> createState() =>
      _DocumentDetailScreenState();
}

class _DocumentDetailScreenState extends ConsumerState<DocumentDetailScreen>
    with SingleTickerProviderStateMixin {
  late int _selectedPageNumber;
  bool _showExtractedText = false;
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _selectedPageNumber = widget.initialPage ?? 1;
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    if (widget.highlightChunkId != null) {
      _pulseController.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant DocumentDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialPage != null &&
        widget.initialPage != oldWidget.initialPage) {
      _selectedPageNumber = widget.initialPage!;
    }
    if (widget.highlightChunkId != null && !_pulseController.isAnimating) {
      _pulseController.repeat(reverse: true);
    } else if (widget.highlightChunkId == null && _pulseController.isAnimating) {
      _pulseController.stop();
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete(DocumentRecord doc) async {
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
      if (mounted) {
        context.pop();
      }
    }
  }

  void _showMetadataSheet(DocumentRecord doc, int chunkCount) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.appColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        final textTheme = Theme.of(ctx).textTheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.pagePadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Document Details', style: textTheme.titleLarge),
                const SizedBox(height: AppSpacing.md),
                CoverCueCard(
                  child: Column(
                    children: [
                      _MetaRow(label: 'Title', value: doc.title),
                      const Divider(height: AppSpacing.lg),
                      _MetaRow(label: 'Category', value: doc.documentType.label),
                      const Divider(height: AppSpacing.lg),
                      _MetaRow(label: 'Pages', value: '${doc.pageCount}'),
                      const Divider(height: AppSpacing.lg),
                      _MetaRow(
                        label: 'Indexed Passages',
                        value: '$chunkCount',
                      ),
                      const Divider(height: AppSpacing.lg),
                      _MetaRow(
                        label: 'Status',
                        value: doc.processingStatus.label,
                      ),
                      const Divider(height: AppSpacing.lg),
                      _MetaRow(
                        label: 'Sync State',
                        value: doc.syncStatus.label,
                      ),
                      if (doc.isDemoData) ...[
                        const Divider(height: AppSpacing.lg),
                        const _MetaRow(
                          label: 'Data Source',
                          value: 'Fictional DEMO DATA',
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final repo = ref.watch(documentRepositoryProvider);
    final doc = repo.getDocument(widget.documentId);

    if (doc == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Document Detail')),
        body: CoverCueBackdrop(
          child: EmptyStateView(
            icon: Icons.description_outlined,
            title: 'Document not found',
            message:
                'This document is not saved in local storage yet. Scan a policy page to view it here.',
            actionLabel: 'Scan Document',
            onAction: () => context.pushReplacement(AppRoutes.scan),
          ),
        ),
      );
    }

    final pages = repo.getPages(widget.documentId);
    final chunks = repo.getChunks(widget.documentId);

    final activePage = pages.isEmpty
        ? null
        : pages.firstWhere(
            (p) => p.pageNumber == _selectedPageNumber,
            orElse: () => pages.first,
          );

    TextChunk? highlightedChunk;
    if (widget.highlightChunkId != null && activePage != null) {
      for (final chunk in chunks) {
        if (chunk.id == widget.highlightChunkId &&
            chunk.pageNumber == activePage.pageNumber) {
          highlightedChunk = chunk;
          break;
        }
      }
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
            tooltip: 'Document metadata',
            onPressed: () => _showMetadataSheet(doc, chunks.length),
            icon: const Icon(Icons.info_outline_rounded),
          ),
          IconButton(
            tooltip: _showExtractedText ? 'Show page image' : 'Show text',
            onPressed: () =>
                setState(() => _showExtractedText = !_showExtractedText),
            icon: Icon(
              _showExtractedText
                  ? Icons.image_outlined
                  : Icons.text_snippet_outlined,
            ),
          ),
          IconButton(
            tooltip: 'Delete document',
            onPressed: () => _confirmDelete(doc),
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      body: CoverCueBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.pagePadding,
                  vertical: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    StatusBadge(
                      label: doc.documentType.label,
                      tone: StatusBadgeTone.info,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    if (doc.isDemoData) ...[
                      const StatusBadge(
                        label: 'DEMO DATA',
                        tone: StatusBadgeTone.warning,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                    ],
                    StatusBadge(
                      label: doc.syncStatus.label,
                      tone: doc.syncStatus == SyncStatus.synced
                          ? StatusBadgeTone.success
                          : StatusBadgeTone.neutral,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    StatusBadge(
                      label: '${pages.length} page${pages.length == 1 ? '' : 's'}',
                      tone: StatusBadgeTone.neutral,
                    ),
                  ],
                ),
              ),
              if (highlightedChunk != null)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.pagePadding,
                    vertical: AppSpacing.xs,
                  ),
                  child: CoverCueCard(
                    variant: CoverCueCardVariant.surface,
                    backgroundColor: colors.highlight.withValues(alpha: 0.45),
                    borderColor: colors.secondary.withValues(alpha: 0.55),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.bookmark_rounded,
                          size: 18,
                          color: colors.secondary,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Highlighted source on page ${highlightedChunk.pageNumber}${highlightedChunk.sectionTitle != null ? ' · ${highlightedChunk.sectionTitle}' : ''}',
                            style: textTheme.labelMedium?.copyWith(
                              color: colors.textPrimary,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (pages.length > 1)
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.pagePadding,
                    ),
                    scrollDirection: Axis.horizontal,
                    itemCount: pages.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(width: AppSpacing.sm),
                    itemBuilder: (context, idx) {
                      final page = pages[idx];
                      final selected =
                          activePage?.pageNumber == page.pageNumber;
                      return ChoiceChip(
                        label: Text('Page ${page.pageNumber}'),
                        selected: selected,
                        onSelected: (_) => setState(
                          () => _selectedPageNumber = page.pageNumber,
                        ),
                        selectedColor: colors.highlight,
                        checkmarkColor: colors.textPrimary,
                        side: BorderSide(
                          color: selected
                              ? colors.secondary.withValues(alpha: 0.7)
                              : colors.border,
                        ),
                        labelStyle: textTheme.labelMedium?.copyWith(
                          color: colors.textPrimary,
                        ),
                      );
                    },
                  ),
                ),
              Expanded(
                child: activePage == null
                    ? const EmptyStateView(
                        icon: Icons.pages_outlined,
                        title: 'No pages yet',
                        message: 'Run processing to generate document pages.',
                      )
                    : AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: _showExtractedText
                            ? _ExtractedTextView(
                                key: ValueKey('text_${activePage.pageNumber}'),
                                page: activePage,
                                highlightedText: highlightedChunk?.content,
                              )
                            : _ZoomablePageView(
                                key: ValueKey('img_${activePage.pageNumber}'),
                                page: activePage,
                                highlightBoxes: highlightedChunk == null &&
                                        (widget.highlightQuote == null ||
                                            widget.highlightQuote!.isEmpty)
                                    ? const []
                                    : resolveHighlightBoxes(
                                        page: activePage,
                                        chunk: highlightedChunk,
                                        quote: widget.highlightQuote,
                                      ),
                                pulse: _pulseController,
                              ),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.pagePadding),
                child: CoverCueButton(
                  label: 'Ask CoverCue',
                  icon: Icons.forum_outlined,
                  onPressed: () => context.push(
                    AppRoutes.documentChatPath(widget.documentId),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  const _MetaRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(child: Text(label, style: textTheme.bodySmall)),
        Flexible(
          child: Text(
            value,
            style: textTheme.titleSmall,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _ZoomablePageView extends StatelessWidget {
  const _ZoomablePageView({
    required this.page,
    required this.pulse,
    super.key,
    this.highlightBoxes = const [],
  });

  final DocumentPage page;
  final List<List<double>> highlightBoxes;
  final Animation<double> pulse;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final file = File(page.imagePath);

    return Padding(
      padding: const EdgeInsets.all(AppSpacing.pagePadding),
      child: CoverCueCard(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: InteractiveViewer(
          minScale: 1,
          maxScale: 4,
          child: Center(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final aspect = (page.imageWidth > 0 && page.imageHeight > 0)
                    ? page.imageWidth / page.imageHeight
                    : 0.72;
                final pageImage = ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: file.existsSync()
                      ? Image.file(file, fit: BoxFit.fill)
                      : Center(
                          child: Text(
                            'Page image unavailable',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                );
                return AspectRatio(
                  aspectRatio: aspect,
                  child: highlightBoxes.isNotEmpty
                      ? AnimatedBuilder(
                          animation: pulse,
                          builder: (context, child) {
                            return CustomPaint(
                              foregroundPainter: _CitationHighlightPainter(
                                boxes: highlightBoxes,
                                fillColor: const Color(0xFFF6E6B8).withValues(
                                  alpha: 0.65 + (pulse.value * 0.25),
                                ),
                                strokeColor: colors.secondary.withValues(
                                  alpha: 0.60 + (pulse.value * 0.35),
                                ),
                              ),
                              child: child,
                            );
                          },
                          child: pageImage,
                        )
                      : pageImage,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _CitationHighlightPainter extends CustomPainter {
  const _CitationHighlightPainter({
    required this.boxes,
    required this.fillColor,
    required this.strokeColor,
  });

  final List<List<double>> boxes;
  final Color fillColor;
  final Color strokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final fillPaint = Paint()
      ..color = fillColor
      ..blendMode = BlendMode.multiply;
    final strokePaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;

    for (final box in boxes) {
      if (box.length != 4) continue;
      final top = (box[0] * size.height - 2).clamp(0.0, size.height);
      final left = (box[1] * size.width - 3).clamp(0.0, size.width);
      final bottom = (box[2] * size.height + 2).clamp(0.0, size.height);
      final right = (box[3] * size.width + 3).clamp(0.0, size.width);

      final rrect = RRect.fromRectAndRadius(
        Rect.fromLTRB(left, top, right, bottom),
        const Radius.circular(5),
      );
      canvas.drawRRect(rrect, fillPaint);
      canvas.drawRRect(rrect, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CitationHighlightPainter oldDelegate) {
    return oldDelegate.boxes != boxes ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.strokeColor != strokeColor;
  }
}

class _ExtractedTextView extends StatelessWidget {
  const _ExtractedTextView({
    required this.page,
    super.key,
    this.highlightedText,
  });

  final DocumentPage page;
  final String? highlightedText;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final text = page.extractedText.trim();

    return ListView(
      padding: const EdgeInsets.all(AppSpacing.pagePadding),
      children: [
        CoverCueCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Page ${page.pageNumber} Extracted Text',
                    style: textTheme.titleSmall,
                  ),
                  const Spacer(),
                  if (text.isNotEmpty)
                    IconButton(
                      tooltip: 'Copy text',
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: text));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Copied page text to clipboard.'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded, size: 18),
                    ),
                ],
              ),
              const Divider(height: AppSpacing.lg),
              if (highlightedText != null && highlightedText!.isNotEmpty) ...[
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: colors.citationOverlay,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: colors.secondary.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Text(
                    highlightedText!,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
              SelectableText(
                text.isEmpty
                    ? 'No readable text was detected on this page.'
                    : text,
                style: textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
