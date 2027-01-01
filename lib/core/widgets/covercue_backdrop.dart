import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';

/// Ambient Espresso & Warm Gold canvas that gives translucent [CoverCueCard]
/// slabs subtle depth without distracting from policy text.
class CoverCueBackdrop extends StatelessWidget {
  const CoverCueBackdrop({
    required this.child,
    super.key,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? [
                  colors.background,
                  const Color(0xFF1D1612),
                  const Color(0xFF231A12),
                ]
              : [
                  colors.background,
                  const Color(0xFFF6EFE2),
                  const Color(0xFFFBF8F2),
                ],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -80,
            right: -60,
            child: IgnorePointer(
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      colors.highlight.withValues(alpha: isDark ? 0.22 : 0.60),
                      colors.highlight.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 40,
            left: -90,
            child: IgnorePointer(
              child: Container(
                width: 260,
                height: 260,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      colors.secondary.withValues(alpha: isDark ? 0.14 : 0.12),
                      colors.secondary.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}
