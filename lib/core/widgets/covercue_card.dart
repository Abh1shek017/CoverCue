import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';

enum CoverCueCardVariant {
  /// Clean solid card surface with subtle hairline border.
  surface,

  /// Translucent frosted-gradient slab card.
  glass,

  /// Rich espresso gradient hero slab with restrained warm-gold sheen.
  heroSlab,
}

class CoverCueCard extends StatelessWidget {
  const CoverCueCard({
    required this.child,
    super.key,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
    this.backgroundColor,
    this.borderColor,
    this.variant = CoverCueCardVariant.glass,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final Color? borderColor;
  final CoverCueCardVariant variant;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(AppSpacing.cardRadius);

    final (Gradient? gradient, Color fallbackBg, Color resolvedBorder, bool blur) =
        switch (variant) {
      CoverCueCardVariant.surface => (
          null,
          backgroundColor ?? colors.surface,
          borderColor ?? colors.border,
          false,
        ),
      CoverCueCardVariant.glass => (
          LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? [
                    colors.surfaceMuted.withValues(alpha: 0.72),
                    colors.surface.withValues(alpha: 0.56),
                  ]
                : [
                    colors.surface.withValues(alpha: 0.86),
                    colors.surfaceMuted.withValues(alpha: 0.62),
                  ],
          ),
          Colors.transparent,
          borderColor ??
              (isDark
                  ? Colors.white.withValues(alpha: 0.09)
                  : colors.border.withValues(alpha: 0.9)),
          true,
        ),
      CoverCueCardVariant.heroSlab => (
          LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isDark
                ? [
                    const Color(0xFF2B211E).withValues(alpha: 0.86),
                    const Color(0xFF1D1714).withValues(alpha: 0.74),
                    colors.secondary.withValues(alpha: 0.22),
                  ]
                : [
                    const Color(0xFF2B211E).withValues(alpha: 0.94),
                    const Color(0xFF3E3028).withValues(alpha: 0.88),
                    const Color(0xFF5A432C).withValues(alpha: 0.84),
                  ],
          ),
          Colors.transparent,
          borderColor ?? colors.secondary.withValues(alpha: isDark ? 0.30 : 0.24),
          true,
        ),
    };

    Widget cardBody = DecoratedBox(
      decoration: BoxDecoration(
        color: gradient == null ? (backgroundColor ?? fallbackBg) : null,
        gradient: gradient,
        borderRadius: radius,
        border: Border.all(color: resolvedBorder, width: 1),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: padding,
            child: child,
          ),
        ),
      ),
    );

    if (blur) {
      cardBody = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
        child: cardBody,
      );
    }

    return ClipRRect(
      borderRadius: radius,
      child: cardBody,
    );
  }
}
