import 'package:material_ui/material_ui.dart';

/// Semantic color tokens for CoverCue's Espresso & Warm Gold palettes.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.background,
    required this.surface,
    required this.surfaceMuted,
    required this.border,
    required this.primary,
    required this.onPrimary,
    required this.buttonBackground,
    required this.buttonForeground,
    required this.secondary,
    required this.highlight,
    required this.citationOverlay,
    required this.textPrimary,
    required this.textMuted,
    required this.success,
    required this.warning,
    required this.danger,
    required this.info,
  });

  final Color background;
  final Color surface;
  final Color surfaceMuted;
  final Color border;
  final Color primary;
  final Color onPrimary;
  final Color buttonBackground;
  final Color buttonForeground;
  final Color secondary;
  final Color highlight;
  final Color citationOverlay;
  final Color textPrimary;
  final Color textMuted;
  final Color success;
  final Color warning;
  final Color danger;
  final Color info;

  /// Light Espresso & Warm Gold palette.
  static const AppColors light = AppColors(
    background: Color(0xFFFAF9F7), // Main screen canvas
    surface: Color(0xFFFFFFFF), // Hero card, status cards, chat bubbles
    surfaceMuted: Color(0xFFF3EFE8), // Soft warm linen tint
    border: Color(0xFFE6E1DA), // 1px dividers and card outlines
    primary: Color(0xFF2B211E), // Near-black espresso
    onPrimary: Color(0xFFFFFFFF),
    buttonBackground: Color(0xFF2B211E), // Primary button fill
    buttonForeground: Color(0xFFFFFFFF),
    secondary: Color(0xFFB88228), // Restrained warm gold
    highlight: Color(0xFFF6E6B8), // Citation highlight
    citationOverlay: Color(0x4DF6DC8E), // ~30% translucent warm gold highlighter
    textPrimary: Color(0xFF1E1A18), // Headings, answers, policy values
    textMuted: Color(0xFF706863), // Subtitles, metadata, timestamps
    success: Color(0xFF47694A),
    warning: Color(0xFFB88228),
    danger: Color(0xFF9E3A33),
    info: Color(0xFF8C6A32),
  );

  /// Dark Espresso & Warm Gold palette with white primary buttons.
  static const AppColors dark = AppColors(
    background: Color(0xFF141210), // Deep espresso canvas
    surface: Color(0xFF1D1916), // Warm dark card
    surfaceMuted: Color(0xFF26211D), // Elevated espresso slab
    border: Color(0xFF322B26), // Warm dark hairline
    primary: Color(0xFFE6C378), // Soft warm gold accent
    onPrimary: Color(0xFF1E160B),
    buttonBackground: Color(0xFFFFFFFF), // White button background
    buttonForeground: Color(0xFF1E1A18), // Espresso button label
    secondary: Color(0xFFD49E3D), // Warm gold
    highlight: Color(0xFF3D311E), // Muted gold wash
    citationOverlay: Color(0x47E6C378), // Translucent gold highlighter
    textPrimary: Color(0xFFF5F2EE), // Soft warm white
    textMuted: Color(0xFFA39A93), // Warm muted stone
    success: Color(0xFF7FA67C),
    warning: Color(0xFFD49E3D),
    danger: Color(0xFFE06D65),
    info: Color(0xFFC9A463),
  );

  @override
  AppColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceMuted,
    Color? border,
    Color? primary,
    Color? onPrimary,
    Color? buttonBackground,
    Color? buttonForeground,
    Color? secondary,
    Color? highlight,
    Color? citationOverlay,
    Color? textPrimary,
    Color? textMuted,
    Color? success,
    Color? warning,
    Color? danger,
    Color? info,
  }) {
    return AppColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      border: border ?? this.border,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      buttonBackground: buttonBackground ?? this.buttonBackground,
      buttonForeground: buttonForeground ?? this.buttonForeground,
      secondary: secondary ?? this.secondary,
      highlight: highlight ?? this.highlight,
      citationOverlay: citationOverlay ?? this.citationOverlay,
      textPrimary: textPrimary ?? this.textPrimary,
      textMuted: textMuted ?? this.textMuted,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      info: info ?? this.info,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      border: Color.lerp(border, other.border, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      buttonBackground:
          Color.lerp(buttonBackground, other.buttonBackground, t)!,
      buttonForeground:
          Color.lerp(buttonForeground, other.buttonForeground, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      highlight: Color.lerp(highlight, other.highlight, t)!,
      citationOverlay: Color.lerp(citationOverlay, other.citationOverlay, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      info: Color.lerp(info, other.info, t)!,
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColors get appColors =>
      Theme.of(this).extension<AppColors>() ?? AppColors.light;
}
