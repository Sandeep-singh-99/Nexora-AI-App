import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import 'chat_palette.dart';

class ChatWelcome extends StatelessWidget {
  const ChatWelcome({super.key, required this.onPromptTap});

  final ValueChanged<String> onPromptTap;

  static const _prompts = [
    (
      icon: Icons.travel_explore_rounded,
      title: 'Research a topic',
      description: 'Explore recent AI breakthroughs',
      prompt:
          'Research recent AI breakthroughs and summarize the most important developments with sources.',
    ),
    (
      icon: Icons.terminal_rounded,
      title: 'Write code',
      description: 'Build a Flutter BLoC example',
      prompt:
          'Write a small Dart 3 example that shows how to use BLoC in Flutter.',
    ),
    (
      icon: Icons.auto_stories_outlined,
      title: 'Learn a concept',
      description: 'Walk through an equation',
      prompt: 'Derive the Euler-Lagrange equation and explain each step.',
    ),
    (
      icon: Icons.sticky_note_2_outlined,
      title: 'Summarize content',
      description: 'Turn a transcript into notes',
      prompt:
          'Help me summarize a video transcript into concise notes. Ask me for the transcript first.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = WorkspacePalette.accent(colors);
    final compact = MediaQuery.sizeOf(context).width < 520;

    return Center(
      child: SingleChildScrollView(
        padding:
            EdgeInsets.fromLTRB(20, compact ? 18 : 28, 20, compact ? 12 : 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 624),
          child: Column(
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: WorkspacePalette.tint(colors),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: accent.withValues(alpha: .24)),
                ),
                child: Padding(
                  padding: EdgeInsets.all(compact ? 8 : 12),
                  child: ChatBrandMark(size: compact ? 38 : 50),
                ),
              ),
              SizedBox(height: compact ? 12 : 20),
              Semantics(
                header: true,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: compact ? 272 : double.infinity,
                  ),
                  child: Text(
                    'What are we working on?',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: colors.textPrimary,
                      fontSize: compact ? 32 : 38,
                      height: 1.1,
                      letterSpacing: -1.65,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              SizedBox(height: compact ? 8 : 10),
              Text(
                'Ask a question or start with a prompt below.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: colors.textSecondary, fontSize: 15, height: 1.45),
              ),
              SizedBox(height: compact ? 18 : 28),
              LayoutBuilder(
                builder: (context, box) {
                  final tileWidth = box.maxWidth >= 520
                      ? (box.maxWidth - 12) / 2
                      : box.maxWidth;
                  return Wrap(
                    spacing: 12,
                    runSpacing: compact ? 8 : 12,
                    children: [
                      for (final prompt in _prompts)
                        SizedBox(
                          width: tileWidth,
                          child: Material(
                            color: colors.card,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(color: colors.borderSubtle),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              focusColor: accent.withValues(alpha: .16),
                              hoverColor: accent.withValues(alpha: .06),
                              onTap: () => onPromptTap(prompt.prompt),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: 12, vertical: compact ? 8 : 12),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 38,
                                      height: 38,
                                      decoration: BoxDecoration(
                                        color: WorkspacePalette.tint(colors),
                                        borderRadius: BorderRadius.circular(11),
                                      ),
                                      child: Icon(prompt.icon,
                                          color: accent, size: 20),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            prompt.title,
                                            style: TextStyle(
                                              color: colors.textPrimary,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            prompt.description,
                                            style: TextStyle(
                                                color: colors.textSecondary,
                                                fontSize: 12),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Icon(Icons.north_east_rounded,
                                        color: accent, size: 16),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
