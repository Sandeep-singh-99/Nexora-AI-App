import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/utils/haptic_utils.dart';
import 'chat_palette.dart';

class ChatInputBar extends StatelessWidget {
  const ChatInputBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.isStreaming,
    required this.isSubmitting,
    required this.onSend,
    required this.onStop,
    required this.onAttachmentTap,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isStreaming;
  final bool isSubmitting;
  final ValueChanged<String> onSend;
  final VoidCallback onStop;
  final VoidCallback onAttachmentTap;

  void _send() {
    final text = controller.text.trim();
    if (isSubmitting || isStreaming || text.isEmpty) return;
    HapticUtils.mediumImpact();
    controller.clear();
    onSend(text);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = WorkspacePalette.accent(colors);

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: ListenableBuilder(
            listenable: focusNode,
            builder: (context, _) => DecoratedBox(
              decoration: BoxDecoration(
                color: colors.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: focusNode.hasFocus ? accent : colors.border,
                ),
                boxShadow: [
                  if (!colors.isDark)
                    const BoxShadow(
                      color: Color(0x10102421),
                      blurRadius: 22,
                      offset: Offset(0, 7),
                    ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CallbackShortcuts(
                    bindings: {
                      const SingleActivator(LogicalKeyboardKey.enter,
                          control: true): _send,
                      const SingleActivator(LogicalKeyboardKey.enter,
                          meta: true): _send,
                    },
                    child: TextField(
                      controller: controller,
                      focusNode: focusNode,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.newline,
                      cursorColor: accent,
                      style: TextStyle(
                          color: colors.textPrimary, fontSize: 15, height: 1.4),
                      decoration: InputDecoration(
                        hintText: 'Message Nexora…',
                        hintStyle: TextStyle(
                            color: colors.textSecondary, fontSize: 15),
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding:
                            const EdgeInsets.fromLTRB(16, 14, 16, 4),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
                    child: Row(
                      children: [
                        IconButton(
                          tooltip: 'Attach document',
                          color: colors.textSecondary,
                          icon: const Icon(Icons.attach_file_rounded, size: 22),
                          onPressed: () {
                            HapticUtils.lightImpact();
                            onAttachmentTap();
                          },
                        ),
                        PopupMenuButton<String>(
                          tooltip: 'Advanced options',
                          icon: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.tune_rounded, color: accent, size: 20),
                              if (MediaQuery.sizeOf(context).width >= 360) ...[
                                const SizedBox(width: 6),
                                Text(
                                  'Advanced',
                                  style: TextStyle(
                                    color: accent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          onSelected: (route) => context.push(route),
                          itemBuilder: (context) => [
                            const PopupMenuItem(
                              value: '/settings',
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(Icons.key_outlined, size: 20),
                                title: Text('Model and API settings'),
                              ),
                            ),
                            const PopupMenuItem(
                              value: '/memory',
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: Icon(Icons.hub_outlined, size: 20),
                                title: Text('Manage memory'),
                              ),
                            ),
                          ],
                        ),
                        const Spacer(),
                        ValueListenableBuilder(
                          valueListenable: controller,
                          builder: (context, value, _) => IconButton.filled(
                            tooltip: isStreaming
                                ? 'Stop generating'
                                : 'Send message',
                            style: IconButton.styleFrom(
                              backgroundColor:
                                  isStreaming ? colors.error : accent,
                              foregroundColor: isStreaming
                                  ? Colors.white
                                  : WorkspacePalette.onAccent(colors),
                              minimumSize: const Size.square(48),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                            ),
                            onPressed: isStreaming
                                ? () {
                                    HapticUtils.heavyImpact();
                                    onStop();
                                  }
                                : value.text.trim().isEmpty || isSubmitting
                                    ? null
                                    : _send,
                            icon: isSubmitting
                                ? SizedBox.square(
                                    dimension: 18,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: accent),
                                  )
                                : Icon(isStreaming
                                    ? Icons.stop_rounded
                                    : Icons.arrow_upward_rounded),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
