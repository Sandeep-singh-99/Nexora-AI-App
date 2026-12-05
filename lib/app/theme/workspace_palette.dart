import 'package:flutter/material.dart';

import 'app_colors.dart';

class WorkspacePalette {
  static Color sidebarBackground(AppColors colors) =>
      colors.isDark ? const Color(0xFF16181C) : colors.surface;

  static Color canvas(AppColors colors) => colors.background;

  static Color accent(AppColors colors) => colors.info;

  static Color tint(AppColors colors) => colors.accentSurface;
}
