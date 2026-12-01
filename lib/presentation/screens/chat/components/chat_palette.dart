import 'package:flutter/material.dart';

import '../../../../app/theme/workspace_palette.dart';

export '../../../../app/theme/workspace_palette.dart';

class ChatBrandMark extends StatelessWidget {
  const ChatBrandMark({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: WorkspacePalette.mint,
            borderRadius: BorderRadius.circular(size * .28),
          ),
          child: Icon(
            Icons.auto_awesome_rounded,
            size: size * .54,
            color: WorkspacePalette.ink,
          ),
        ),
      ),
    );
  }
}
