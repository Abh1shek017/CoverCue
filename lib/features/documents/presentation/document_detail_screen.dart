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
import '../../scanner/application/document_processing_controller.dart';
import '../domain/models/document_models.dart';

/// Screen 6: Document Detail viewer with `InteractiveViewer` pinch-to-zoom,
/// page switcher, extracted text tab with copy, and normalized bounding-box
/// highlight overlay for citation jumps (`?page=N&highlight=<chunkId>`).
class DocumentDetailScreen extends ConsumerStatefulWidget {
  const DocumentDetailScreen({
    required this.documentId,
    this.initialPage,
    this.highlightChunkId,
    super.key,
  });

  final String documentId;
  final int? initialPage;
  final String? highlightChunkId;

  @override
  ConsumerState<DocumentDetailScreen> createState() =>
      _DocumentDetailScreenState();
}

class _DocumentDetailScreenState extends ConsumerState<DocumentDetailScreen> {
  late int _selectedPageNumber;
  bool _showExtractedText = false;

  @override
  void initState() {
    super.initState();
    _selectedPageNumber = widget.initialPage ?? 1;
  }

  @override
  void didUpdateWidget(covariant DocumentDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialPage != null &&
        widget.initialPage != oldWidget.initialPage) {
      _selectedPageNumber = widget.initialPage!;
    }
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
            tooltip: _showExtractedText ? 'Show page image' : 'Show text',
            onPressed: () =>
                setState(() => _showExtractedText = !_showExtractedText),
            icon: Icon(
              _showExtractedText
                  ? Icons.image_outlined
                  : Icons.text_snippet_outlined,
            ),
          ),
        ],
      ),
      body: CoverCueBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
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
                    StatusBadge(
                      label: doc.processingStatus.label,
                      tone: StatusBadgeTone.success,
                    ),
                    const Spacer(),
                    Text(
                      '${pages.length} page${pages.length == 1 ? '' : 's'}',
                      style: textTheme.bodySmall,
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
                        labelStyle: textTheme.labelMedium?.copyWith(
                          color: selected
                              ? const Color(0xFF1E1A18)
                              : colors.textPrimary,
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
                    : _showExtractedText
                        ? _ExtractedTextView(
                            page: activePage,
                            highlightedText: highlightedChunk?.content,
                          )
                        : _ZoomablePageView(
                            page: activePage,
                            highlightBox: highlightedChunk?.boundingBox,
                          ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.pagePadding),
                child: CoverCueButton(
                  label: 'Ask CoverCue about this document',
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

class _ZoomablePageView extends StatelessWidget {
  const _ZoomablePageView({
    required this.page,
    this.highlightBox,
  });

  final DocumentPage page;
  final List<double>? highlightBox;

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
                return AspectRatio(
                  aspectRatio: aspect,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: file.existsSync()
                            ? Image.file(file, fit: BoxFit.fill)
                            : Center(
                                child: Text(
                                  'Page image unavailable',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                      ),
                      if (highlightBox != null && highlightBox!.length == 4)
                        CustomPaint(
                          painter: _CitationHighlightPainter(
                            box: highlightBox!,
                            fillColor: colors.citationOverlay,
                            strokeColor: colors.secondary,
                          ),
                        ),
                    ],
                  ),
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
    required this.box,
    required this.fillColor,
    required this.strokeColor,
  });

  final List<double> box; // [ymin, xmin, ymax, xmax] normalized 0..1
  final Color fillColor;
  final Color strokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final top = (box[0] * size.height - 4).clamp(0.0, size.height);
    final left = (box[1] * size.width - 4).clamp(0.0, size.width);
    final bottom = (box[2] * size.height + 4).clamp(0.0, size.height);
    final right = (box[3] * size.width + 4).clamp(0.0, size.width);

    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTRB(left, top, right, bottom),
      const Radius.circular(6),
    );
    canvas.drawRRect(rrect, Paint()..color = fillColor);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _CitationHighlightPainter oldDelegate) {
    return oldDelegate.box != box ||
        oldDelegate.fillColor != fillColor ||
        oldDelegate.strokeColor != strokeColor;
  }
}

class _ExtractedTextView extends StatelessWidget {
  const _ExtractedTextView({
    required this.page,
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
