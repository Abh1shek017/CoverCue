import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';

enum CoverCueButtonVariant { primary, secondary, text }

class CoverCueButton extends StatelessWidget {
  const CoverCueButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.icon,
    this.variant = CoverCueButtonVariant.primary,
    this.isLoading = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final CoverCueButtonVariant variant;
  final bool isLoading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final effectiveOnPressed = isLoading ? null : onPressed;

    final content = isLoading
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              valueColor: AlwaysStoppedAnimation<Color>(
                variant == CoverCueButtonVariant.primary
                    ? colors.buttonForeground
                    : colors.primary,
              ),
            ),
          )
        : Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20),
                const SizedBox(width: AppSpacing.sm),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );

    final minSize = Size(
      expand ? double.infinity : 0,
      AppSpacing.buttonHeight,
    );

    return switch (variant) {
      CoverCueButtonVariant.primary => FilledButton(
          onPressed: effectiveOnPressed,
          style: FilledButton.styleFrom(minimumSize: minSize),
          child: content,
        ),
      CoverCueButtonVariant.secondary => OutlinedButton(
          onPressed: effectiveOnPressed,
          style: OutlinedButton.styleFrom(minimumSize: minSize),
          child: content,
        ),
      CoverCueButtonVariant.text => TextButton(
          onPressed: effectiveOnPressed,
          child: content,
        ),
    };
  }
}
