import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/widgets/covercue_backdrop.dart';
import '../../../core/widgets/covercue_button.dart';
import '../../../core/widgets/covercue_card.dart';

/// Screen 1: Minimal warm editorial onboarding with single Get Started CTA.
class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  Future<void> _complete(BuildContext context, WidgetRef ref) async {
    await ref.read(localStorageServiceProvider).setHasSeenOnboarding(true);
    if (context.mounted) {
      context.go(AppRoutes.dashboard);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: CoverCueBackdrop(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.pagePadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Spacer(),
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF2B211E) : colors.primary,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: colors.secondary.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Icon(
                    Icons.folder_copy_outlined,
                    color: isDark ? colors.primary : colors.highlight,
                    size: 28,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Text(
                  AppConstants.appName,
                  style: textTheme.displaySmall,
                ),
                if (AppConstants.appTagline.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(AppConstants.appTagline, style: textTheme.bodyMedium),
                ],
                const SizedBox(height: AppSpacing.lg),
                Text(
                  'Scan paper policies offline and get plain-language answers backed by highlighted page citations.',
                  style: textTheme.bodyLarge?.copyWith(color: colors.textMuted),
                ),
                const SizedBox(height: AppSpacing.xl),
                CoverCueCard(
                  child: Column(
                    children: [
                      _FeatureRow(
                        icon: Icons.document_scanner_outlined,
                        title: 'Capture multi-page policies',
                        subtitle:
                            'Edge detection, crop, and offline OCR right on your phone.',
                      ),
                      const Divider(height: AppSpacing.xl),
                      _FeatureRow(
                        icon: Icons.verified_outlined,
                        title: 'Answers with proof',
                        subtitle:
                            'Every AI answer links directly to the highlighted source passage.',
                      ),
                      const Divider(height: AppSpacing.xl),
                      _FeatureRow(
                        icon: Icons.wifi_off_rounded,
                        title: 'Built for offline meetings',
                        subtitle:
                            'Scans save locally and queued questions sync when reconnected.',
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                CoverCueButton(
                  label: 'Get Started',
                  icon: Icons.arrow_forward_rounded,
                  onPressed: () => _complete(context, ref),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: colors.highlight.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, size: 20, color: const Color(0xFF1E1A18)),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: textTheme.titleSmall),
              const SizedBox(height: 2),
              Text(subtitle, style: textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }
}
