import 'package:flutter/material.dart';
import 'app_colors.dart';

export 'app_colors.dart';

class ColorPalette {
  ColorPalette._();

  static AppColors of(BuildContext context) => AppColors.of(context);

  // Neutral backgrounds
  static const Color obsidianBackground = Color(0xFF1C1E23);
  static const Color elevatedSurface = Color(0xFF23262D);
  static const Color elevatedCard = Color(0xFF292D35);
  static const Color elevatedCardHover = Color(0xFF323741);
  static const Color subtleBorder = Color(0xFF7D8796);
  static const Color lighterBorder = Color(0xFF808080);

  // Text colors
  static const Color textPrimary = Color(0xFFF0F3F8);
  static const Color textSecondary = Color(0xFFCED6E2);
  static const Color textMuted = Color(0xFFACB7C7);

  // Accent swatches in settings
  static const Color indigoAccent = Color(0xFFA7C8F5); // Clean neutral slate blue
  static const Color violetAccent = Color(0xFFA8A8A8); // Clean slate gray
  static const Color emeraldAccent = Color(0xFF8AD7A3); // Clean emerald
  static const Color amberAccent = Color(0xFFF2C476); // Clean amber
  static const Color cyanAccent = Color(0xFF81CBD9); // Clean sky blue
  static const Color roseAccent = Color(0xFFD987A1); // Clean rose/red

  // Status colors
  static const Color success = Color(0xFF8AD7A3);
  static const Color warning = Color(0xFFF2C476);
  static const Color error = Color(0xFFFFA6A6);
  static const Color info = Color(0xFFA7C8F5);

  // Bubble colors
  static const Color userBubble = Color(0xFF333A46);
  static const Color aiBubble = Color(0xFF1C1E23);

  // Clean overlays
  static Color glassBackground = const Color(0xFF23262D);
  static Color glassBorder = const Color(0xFF7D8796);
}
