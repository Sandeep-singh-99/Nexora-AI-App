import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';

export '../../../../app/theme/workspace_palette.dart';

class ChatBrandMark extends StatelessWidget {
  const ChatBrandMark({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.button,
            borderRadius: BorderRadius.circular(size * .28),
          ),
          child: Icon(
            Icons.auto_awesome_rounded,
            size: size * .54,
            color: colors.textPrimary,
          ),
        ),
      ),
    );
  }
}
