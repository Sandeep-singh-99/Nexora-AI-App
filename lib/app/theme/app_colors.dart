import 'package:flutter/material.dart';

class AppColors extends ThemeExtension<AppColors> {
  final Brightness brightness;
  final Color background;
  final Color surface;
  final Color card;
  final Color cardHover;
  final Color border;
  final Color borderSubtle;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color primary;
  final Color onPrimary;
  final Color userBubble;
  final Color onUserBubble;
  final Color aiBubble;
  final Color onAiBubble;
  final Color success;
  final Color warning;
  final Color error;
  final Color info;

  const AppColors({
    required this.brightness,
    required this.background,
    required this.surface,
    required this.card,
    required this.cardHover,
    required this.border,
    required this.borderSubtle,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.primary,
    required this.onPrimary,
    required this.userBubble,
    required this.onUserBubble,
    required this.aiBubble,
    required this.onAiBubble,
    required this.success,
    required this.warning,
    required this.error,
    required this.info,
  });

  bool get isDark => brightness == Brightness.dark;

  static AppColors of(BuildContext context) {
    return Theme.of(context).extension<AppColors>() ??
        (Theme.of(context).brightness == Brightness.dark ? dark : light);
  }

  Color get button => isDark ? const Color(0xFF474E59) : const Color(0xFFE3E8EF);
  Color get accentSurface => isDark ? const Color(0xFF29394F) : const Color(0xFFE7EFFA);
  Color get dangerFill => isDark ? const Color(0xFF81363B) : const Color(0xFFFCE8E8);
  Color get successFill => isDark ? const Color(0xFF254C36) : const Color(0xFFE3F2E8);

  static const AppColors light = AppColors(
    brightness: Brightness.light,
    background: Color(0xFFF7F8FA),
    surface: Color(0xFFEEF1F5),
    card: Color(0xFFFFFFFF),
    cardHover: Color(0xFFE9EDF3),
    border: Color(0xFF7D8796),
    borderSubtle: Color(0xFFD8DFE8),
    textPrimary: Color(0xFF202733),
    textSecondary: Color(0xFF465163),
    textMuted: Color(0xFF596677),
    primary: Color(0xFF303946),
    onPrimary: Color(0xFFFFFFFF),
    userBubble: Color(0xFFE8EDF4),
    onUserBubble: Color(0xFF202733),
    aiBubble: Color(0xFFF7F8FA),
    onAiBubble: Color(0xFF202733),
    success: Color(0xFF20653A),
    warning: Color(0xFF865100),
    error: Color(0xFFA72A34),
    info: Color(0xFF315989),
  );

  static const AppColors dark = AppColors(
    brightness: Brightness.dark,
    background: Color(0xFF1C1E23),
    surface: Color(0xFF23262D),
    card: Color(0xFF292D35),
    cardHover: Color(0xFF323741),
    border: Color(0xFF7D8796),
    borderSubtle: Color(0xFF3D4450),
    textPrimary: Color(0xFFF0F3F8),
    textSecondary: Color(0xFFCED6E2),
    textMuted: Color(0xFFACB7C7),
    primary: Color(0xFFDDE5EF),
    onPrimary: Color(0xFF222933),
    userBubble: Color(0xFF333A46),
    onUserBubble: Color(0xFFF0F3F8),
    aiBubble: Color(0xFF1C1E23),
    onAiBubble: Color(0xFFF0F3F8),
    success: Color(0xFF8AD7A3),
    warning: Color(0xFFF2C476),
    error: Color(0xFFFFA6A6),
    info: Color(0xFFADC9EE),
  );

  @override
  ThemeExtension<AppColors> copyWith({
    Brightness? brightness,
    Color? background,
    Color? surface,
    Color? card,
    Color? cardHover,
    Color? border,
    Color? borderSubtle,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? primary,
    Color? onPrimary,
    Color? userBubble,
    Color? onUserBubble,
    Color? aiBubble,
    Color? onAiBubble,
    Color? success,
    Color? warning,
    Color? error,
    Color? info,
  }) {
    return AppColors(
      brightness: brightness ?? this.brightness,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      card: card ?? this.card,
      cardHover: cardHover ?? this.cardHover,
      border: border ?? this.border,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      primary: primary ?? this.primary,
      onPrimary: onPrimary ?? this.onPrimary,
      userBubble: userBubble ?? this.userBubble,
      onUserBubble: onUserBubble ?? this.onUserBubble,
      aiBubble: aiBubble ?? this.aiBubble,
      onAiBubble: onAiBubble ?? this.onAiBubble,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      info: info ?? this.info,
    );
  }

  @override
  ThemeExtension<AppColors> lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      card: Color.lerp(card, other.card, t)!,
      cardHover: Color.lerp(cardHover, other.cardHover, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t)!,
      userBubble: Color.lerp(userBubble, other.userBubble, t)!,
      onUserBubble: Color.lerp(onUserBubble, other.onUserBubble, t)!,
      aiBubble: Color.lerp(aiBubble, other.aiBubble, t)!,
      onAiBubble: Color.lerp(onAiBubble, other.onAiBubble, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
      info: Color.lerp(info, other.info, t)!,
    );
  }
}

extension AppColorsBuildContextExtension on BuildContext {
  AppColors get colors => AppColors.of(this);
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
}
