import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/widgets/covercue_card.dart';
import '../domain/models/chat_models.dart';

/// Screen 8: Source References expandable card list & modal sheet.
/// Tapping any verified citation jumps straight to the matching page and
/// highlights its normalized bounding box.
class SourceReferenceCard extends StatelessWidget {
  const SourceReferenceCard({
    required this.reference,
    super.key,
    this.onTapOverride,
  });

  final SourceReference reference;
  final VoidCallback? onTapOverride;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return CoverCueCard(
      variant: CoverCueCardVariant.surface,
      padding: const EdgeInsets.all(AppSpacing.md),
      borderColor: colors.secondary.withValues(alpha: 0.35),
      onTap: onTapOverride ??
          () => context.push(
                AppRoutes.documentDetailPath(
                  reference.documentId,
                  page: reference.pageNumber,
                  highlightChunkId: reference.chunkId,
                  quote: reference.quotedText,
                ),
              ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: colors.highlight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Page ${reference.pageNumber}',
                  style: textTheme.labelSmall?.copyWith(
                    color: const Color(0xFF1E1A18),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  reference.sectionTitle?.isNotEmpty == true
                      ? reference.sectionTitle!
                      : reference.documentTitle,
                  style: textTheme.labelMedium?.copyWith(
                    color: colors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(
                Icons.arrow_outward_rounded,
                size: 16,
                color: colors.secondary,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '"${reference.quotedText}"',
            style: textTheme.bodySmall?.copyWith(
              fontStyle: FontStyle.italic,
              color: colors.textMuted,
            ),
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

Future<void> showSourceReferencesSheet(
  BuildContext context, {
  required List<SourceReference> references,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.appColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (sheetContext) {
      final textTheme = Theme.of(sheetContext).textTheme;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.pagePadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Source References (${references.length})',
                style: textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Tap any verified citation to jump directly to the highlighted passage.',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: AppSpacing.lg),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: references.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.sm),
                  itemBuilder: (context, index) {
                    final ref = references[index];
                    return SourceReferenceCard(
                      reference: ref,
                      onTapOverride: () {
                        Navigator.of(sheetContext).pop();
                        context.push(
                          AppRoutes.documentDetailPath(
                            ref.documentId,
                            page: ref.pageNumber,
                            highlightChunkId: ref.chunkId,
                            quote: ref.quotedText,
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
