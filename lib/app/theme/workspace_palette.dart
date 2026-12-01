import 'package:flutter/material.dart';

import 'app_colors.dart';

class WorkspacePalette {
  static const ink = Color(0xFF102421);
  static const mint = Color(0xFFA9F2CB);
  static const sidebarMuted = Color(0xFFBDD0C7);
  static const sidebarLine = Color(0xFF466057);

  static Color canvas(AppColors colors) =>
      colors.isDark ? const Color(0xFF12191A) : const Color(0xFFF7F8F4);

  static Color accent(AppColors colors) =>
      colors.isDark ? mint : const Color(0xFF165D47);

  static Color onAccent(AppColors colors) => colors.isDark ? ink : Colors.white;

  static Color tint(AppColors colors) =>
      colors.isDark ? const Color(0xFF233D33) : const Color(0xFFE1F0E5);
}
