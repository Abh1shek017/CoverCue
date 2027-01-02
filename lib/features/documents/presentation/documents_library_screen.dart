import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/covercue_backdrop.dart';
import '../../../core/widgets/empty_state_view.dart';
import '../../../shared/models/enums.dart';
import '../../dashboard/presentation/home_dashboard_screen.dart';
import '../../scanner/application/document_processing_controller.dart';
import '../application/documents_controller.dart';
import '../domain/models/document_models.dart';

enum _LibrarySort { newest, oldest, title }

/// Pure filter/sort helper so Library search logic is unit-testable.
List<DocumentRecord> filterAndSortDocuments({
  required List<DocumentRecord> documents,
  required String query,
  required DocumentType? category,
  required Map<String, String> extractedTextByDocId,
  required bool sortByTitle,
  required bool newestFirst,
}) {
  final q = query.trim().toLowerCase();
  final filtered = documents.where((doc) {
    if (category != null && doc.documentType != category) return false;
    if (q.isEmpty) return true;
    if (doc.title.toLowerCase().contains(q)) return true;
    final body = extractedTextByDocId[doc.id]?.toLowerCase() ?? '';
    return body.contains(q);
  }).toList();

  filtered.sort((a, b) {
    if (sortByTitle) {
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    }
    return newestFirst
        ? b.updatedAt.compareTo(a.updatedAt)
        : a.updatedAt.compareTo(b.updatedAt);
  });
  return filtered;
}

/// Screen 5: Documents Library with live search (title + OCR text), category
/// filters, sort options, thumbnails, status badges, and safe delete.
class DocumentsLibraryScreen extends ConsumerStatefulWidget {
  const DocumentsLibraryScreen({super.key});

  @override
  ConsumerState<DocumentsLibraryScreen> createState() =>
      _DocumentsLibraryScreenState();
}

class _DocumentsLibraryScreenState
    extends ConsumerState<DocumentsLibraryScreen> {
  final _searchController = TextEditingController();
  DocumentType? _selectedCategory;
  _LibrarySort _sort = _LibrarySort.newest;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete(DocumentRecord doc) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete document?'),
        content: Text(
          'This removes "${doc.title}", its local page images, extracted text, and index from this device.',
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

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final allDocs = ref.watch(documentsListProvider);
    final docRepo = ref.watch(documentRepositoryProvider);

    final extractedByDocId = <String, String>{
      for (final doc in allDocs)
        doc.id: docRepo.getPages(doc.id).map((p) => p.extractedText).join(' '),
    };

    final filtered = filterAndSortDocuments(
      documents: allDocs,
      query: _searchController.text,
      category: _selectedCategory,
      extractedTextByDocId: extractedByDocId,
      sortByTitle: _sort == _LibrarySort.title,
      newestFirst: _sort == _LibrarySort.newest,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Documents'),
        actions: [
          PopupMenuButton<_LibrarySort>(
            tooltip: 'Sort documents',
            icon: const Icon(Icons.sort_rounded),
            initialValue: _sort,
            onSelected: (value) => setState(() => _sort = value),
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: _LibrarySort.newest,
                child: Text('Newest first'),
              ),
              PopupMenuItem(
                value: _LibrarySort.oldest,
                child: Text('Oldest first'),
              ),
              PopupMenuItem(
                value: _LibrarySort.title,
                child: Text('Title A–Z'),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Scan document',
        backgroundColor: colors.buttonBackground,
        foregroundColor: colors.buttonForeground,
        onPressed: () async {
          await context.push(AppRoutes.scan);
          ref.read(documentsListProvider.notifier).refresh();
        },
        child: const Icon(Icons.document_scanner_outlined),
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
                child: TextField(
                  controller: _searchController,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Search titles or policy text...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              _searchController.clear();
                              setState(() {});
                            },
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
                  ),
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.pagePadding,
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.sm),
                      child: ChoiceChip(
                        label: const Text('All'),
                        selected: _selectedCategory == null,
                        selectedColor: colors.highlight,
                        checkmarkColor: colors.textPrimary,
                        side: BorderSide(
                          color: _selectedCategory == null
                              ? colors.secondary.withValues(alpha: 0.7)
                              : colors.border,
                        ),
                        labelStyle: textTheme.labelMedium?.copyWith(
                          color: colors.textPrimary,
                        ),
                        onSelected: (_) =>
                            setState(() => _selectedCategory = null),
                      ),
                    ),
                    for (final type in DocumentType.values)
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.sm),
                        child: ChoiceChip(
                          label: Text(type.label),
                          selected: _selectedCategory == type,
                          selectedColor: colors.highlight,
                          checkmarkColor: colors.textPrimary,
                          side: BorderSide(
                            color: _selectedCategory == type
                                ? colors.secondary.withValues(alpha: 0.7)
                                : colors.border,
                          ),
                          labelStyle: textTheme.labelMedium?.copyWith(
                            color: colors.textPrimary,
                          ),
                          onSelected: (_) =>
                              setState(() => _selectedCategory = type),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Expanded(
                child: allDocs.isEmpty
                    ? EmptyStateView(
                        icon: Icons.folder_open_outlined,
                        title: 'Your folder is empty',
                        message:
                            'Scan a paper policy or load the fictional sample policy to start searching.',
                        actionLabel: 'Scan Document',
                        onAction: () => context.push(AppRoutes.scan),
                      )
                    : filtered.isEmpty
                        ? EmptyStateView(
                            icon: Icons.search_off_rounded,
                            title: 'No matching documents',
                            message:
                                'Try a different keyword or clear your category filter.',
                            actionLabel: 'Clear Filters',
                            onAction: () {
                              _searchController.clear();
                              setState(() => _selectedCategory = null);
                            },
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.pagePadding,
                              AppSpacing.xs,
                              AppSpacing.pagePadding,
                              88,
                            ),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: AppSpacing.sm),
                            itemBuilder: (context, index) {
                              final doc = filtered[index];
                              return DocumentListCard(
                                document: doc,
                                onTap: () async {
                                  await context.push(
                                    doc.processingStatus ==
                                            ProcessingStatus.ready
                                        ? AppRoutes.documentDetailPath(doc.id)
                                        : AppRoutes.processingPath(doc.id),
                                  );
                                  ref
                                      .read(documentsListProvider.notifier)
                                      .refresh();
                                },
                                trailing: IconButton(
                                  tooltip: 'Delete document',
                                  onPressed: () => _confirmDelete(doc),
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    color: colors.textMuted,
                                    size: 20,
                                  ),
                                ),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
