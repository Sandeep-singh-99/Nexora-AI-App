import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/utils/haptic_utils.dart';
import '../../../../domain/entities/conversation_entity.dart';
import '../../../blocs/auth/auth_bloc.dart';
import '../../../blocs/auth/auth_state.dart';
import '../../../blocs/conversation/conversation_bloc.dart';
import '../../../blocs/conversation/conversation_event.dart';
import '../../../blocs/conversation/conversation_state.dart';
import 'chat_palette.dart';

class ConversationDrawer extends StatefulWidget {
  const ConversationDrawer({
    super.key,
    required this.onSelect,
    required this.onNewChat,
    required this.onClose,
    required this.isModal,
  });

  final ValueChanged<String> onSelect;
  final VoidCallback onNewChat;
  final VoidCallback onClose;
  final bool isModal;

  @override
  State<ConversationDrawer> createState() => _ConversationDrawerState();
}

enum _ConversationAction { rename, pin, archive, delete }

class _ConversationDrawerState extends State<ConversationDrawer> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(String route) {
    HapticUtils.lightImpact();
    if (widget.isModal) widget.onClose();
    context.push(route);
  }

  Future<void> _rename(ConversationEntity conversation) async {
    var title = conversation.title;
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Rename chat'),
        content: TextFormField(
          initialValue: title,
          autofocus: true,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(labelText: 'Chat title'),
          onChanged: (value) => title = value,
          onFieldSubmitted: (_) => Navigator.pop(dialogContext, title.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, title.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (mounted && result != null && result.isNotEmpty) {
      context.read<ConversationBloc>().add(
            UpdateConversationDetails(id: conversation.id, title: result),
          );
    }
  }

  Future<void> _confirmDelete(ConversationEntity chat) async {
    final colors = context.colors;
    final danger = _deleteColor(colors);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        scrollable: true,
        backgroundColor: colors.card,
        icon: Icon(Icons.delete_outline_rounded, color: danger),
        title: const Text('Delete chat?'),
        content: Text(
          '“${chat.title}” and its messages will be permanently deleted.',
          style: TextStyle(color: colors.textSecondary),
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: danger,
              foregroundColor: colors.isDark ? colors.background : Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      HapticUtils.mediumImpact();
      context.read<ConversationBloc>().add(DeleteConversationEvent(chat.id));
    }
  }

  Color _deleteColor(AppColors colors) =>
      colors.isDark ? const Color(0xFFFCA5A5) : colors.error;

  @override
  Widget build(BuildContext context) {
    const sidebarScheme = ColorScheme.dark(
      primary: WorkspacePalette.mint,
      onPrimary: WorkspacePalette.ink,
      surface: WorkspacePalette.ink,
      onSurface: Colors.white,
      onSurfaceVariant: WorkspacePalette.sidebarMuted,
      outline: WorkspacePalette.sidebarLine,
    );
    final theme = Theme.of(context).copyWith(
      colorScheme: sidebarScheme,
      iconTheme: const IconThemeData(color: WorkspacePalette.sidebarMuted),
      textTheme: Theme.of(context).textTheme.apply(
            bodyColor: Colors.white,
            displayColor: Colors.white,
          ),
    );
    final sidebar = Theme(
      data: theme,
      child: Material(
        color: WorkspacePalette.ink,
        child: SafeArea(
          right: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: BlocBuilder<ConversationBloc, ConversationState>(
                  builder: (context, state) => CustomScrollView(
                    key: const PageStorageKey('chat-sidebar'),
                    slivers: [
                      SliverToBoxAdapter(child: _workspaceControls()),
                      ..._history(state),
                    ],
                  ),
                ),
              ),
              const Divider(height: 1, color: WorkspacePalette.sidebarLine),
              _profile(),
            ],
          ),
        ),
      ),
    );

    if (!widget.isModal) return sidebar;
    return Drawer(
      width: 316,
      backgroundColor: WorkspacePalette.ink,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(22)),
      ),
      child: sidebar,
    );
  }

  Widget _workspaceControls() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const ChatBrandMark(),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Nexora AI',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.5,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close sidebar',
                onPressed: widget.onClose,
                icon: const Icon(Icons.menu_open_rounded),
              ),
            ],
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: widget.onNewChat,
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text('New chat'),
            style: FilledButton.styleFrom(
              backgroundColor: WorkspacePalette.mint,
              foregroundColor: WorkspacePalette.ink,
              alignment: AlignmentDirectional.centerStart,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            cursorColor: WorkspacePalette.mint,
            style: const TextStyle(color: Colors.white, fontSize: 14),
            decoration: InputDecoration(
              hintText: 'Search chats',
              hintStyle: const TextStyle(color: WorkspacePalette.sidebarMuted),
              prefixIcon: const Icon(Icons.search_rounded,
                  size: 20, color: WorkspacePalette.sidebarMuted),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () => setState(_search.clear),
                      icon: const Icon(Icons.close_rounded,
                          size: 20, color: WorkspacePalette.sidebarMuted),
                    ),
              fillColor: const Color(0xFF1D352E),
              filled: true,
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              enabledBorder: _searchBorder(WorkspacePalette.sidebarLine),
              focusedBorder: _searchBorder(WorkspacePalette.mint),
            ),
          ),
          const SizedBox(height: 12),
          _navigation('Documents', Icons.folder_open_outlined, '/documents'),
          _navigation('Memory', Icons.hub_outlined, '/memory'),
          const SizedBox(height: 8),
          const Divider(height: 1, color: WorkspacePalette.sidebarLine),
        ],
      ),
    );
  }

  OutlineInputBorder _searchBorder(Color color) => OutlineInputBorder(
        borderSide: BorderSide(color: color),
        borderRadius: BorderRadius.circular(12),
      );

  Widget _navigation(String label, IconData icon, String route) {
    return ListTile(
      minTileHeight: 48,
      minLeadingWidth: 20,
      horizontalTitleGap: 12,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      leading: Icon(icon, size: 20, color: WorkspacePalette.sidebarMuted),
      title: Text(label,
          style: const TextStyle(color: Colors.white, fontSize: 14)),
      onTap: () => _open(route),
    );
  }

  List<Widget> _history(ConversationState state) {
    final loaded = state is ConversationLoaded
        ? state.copyWith(searchQuery: _search.text.trim())
        : null;
    final sections = loaded == null
        ? <String, List<ConversationEntity>>{}
        : {
            'Pinned': loaded.pinnedConversations,
            ...loaded.categorizedUnpinned,
            'Archived': loaded.archivedConversations,
          };

    return [
      if (sections.values.every((chats) => chats.isEmpty))
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: switch (state) {
                ConversationInitial() ||
                ConversationLoading() =>
                  const CircularProgressIndicator(color: WorkspacePalette.mint),
                ConversationError() => TextButton(
                    onPressed: () => context
                        .read<ConversationBloc>()
                        .add(const LoadConversations()),
                    child: const Text('Retry loading chats'),
                  ),
                _ => Text(
                    _search.text.trim().isEmpty
                        ? 'No conversations yet'
                        : 'No matching chats',
                    textAlign: TextAlign.center,
                    style:
                        const TextStyle(color: WorkspacePalette.sidebarMuted),
                  ),
              },
            ),
          ),
        )
      else
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          sliver: SliverList.list(
            children: [
              for (final MapEntry(key: label, value: chats) in sections.entries)
                if (chats.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                    child: Semantics(
                      header: true,
                      child: Text(
                        label,
                        style: const TextStyle(
                          color: WorkspacePalette.sidebarMuted,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  for (final chat in chats)
                    _conversationTile(chat,
                        selected: loaded?.selectedConversationId == chat.id),
                ],
            ],
          ),
        ),
    ];
  }

  Widget _conversationTile(ConversationEntity chat, {required bool selected}) {
    return Dismissible(
      key: ValueKey(chat.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: AlignmentDirectional.centerEnd,
        padding: const EdgeInsetsDirectional.only(end: 16),
        decoration: BoxDecoration(
          color: const Color(0xFF8D2F3A),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      confirmDismiss: (_) async {
        await _confirmDelete(chat);
        return false;
      },
      child: ListTile(
        minTileHeight: 48,
        minLeadingWidth: 20,
        horizontalTitleGap: 10,
        contentPadding: const EdgeInsetsDirectional.only(start: 12, end: 2),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        selected: selected,
        selectedTileColor: const Color(0xFF29483C),
        leading: Icon(
          chat.isPinned
              ? Icons.push_pin_outlined
              : Icons.chat_bubble_outline_rounded,
          size: 18,
          color:
              selected ? WorkspacePalette.mint : WorkspacePalette.sidebarMuted,
        ),
        title: Text(
          chat.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: selected ? WorkspacePalette.mint : Colors.white,
            fontSize: 14,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
        trailing: Builder(
          builder: (context) => PopupMenuButton<_ConversationAction>(
            tooltip: 'Options for ${chat.title}',
            color: context.colors.card,
            surfaceTintColor: Colors.transparent,
            elevation: 8,
            position: PopupMenuPosition.under,
            offset: const Offset(0, 4),
            constraints: const BoxConstraints(minWidth: 184, maxWidth: 248),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: context.colors.border),
            ),
            icon: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .07),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                child: Icon(Icons.more_horiz_rounded,
                    size: 19, color: WorkspacePalette.sidebarMuted),
              ),
            ),
            onSelected: (action) {
              final bloc = context.read<ConversationBloc>();
              switch (action) {
                case _ConversationAction.rename:
                  _rename(chat);
                case _ConversationAction.pin:
                  bloc.add(UpdateConversationDetails(
                      id: chat.id, isPinned: !chat.isPinned));
                case _ConversationAction.archive:
                  bloc.add(UpdateConversationDetails(
                      id: chat.id, isArchived: !chat.isArchived));
                case _ConversationAction.delete:
                  _confirmDelete(chat);
              }
            },
            itemBuilder: (context) => [
              _action(
                  _ConversationAction.rename, Icons.edit_outlined, 'Rename'),
              _action(_ConversationAction.pin, Icons.push_pin_outlined,
                  chat.isPinned ? 'Unpin' : 'Pin'),
              _action(_ConversationAction.archive, Icons.archive_outlined,
                  chat.isArchived ? 'Unarchive' : 'Archive'),
              const PopupMenuDivider(),
              _action(_ConversationAction.delete, Icons.delete_outline_rounded,
                  'Delete'),
            ],
          ),
        ),
        onTap: () => widget.onSelect(chat.id),
      ),
    );
  }

  PopupMenuItem<_ConversationAction> _action(
          _ConversationAction action, IconData icon, String label) =>
      PopupMenuItem(
        value: action,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Builder(
          builder: (context) {
            final color = action == _ConversationAction.delete
                ? _deleteColor(context.colors)
                : context.colors.textPrimary;
            return Row(
              children: [
                Icon(icon, color: color, size: 19),
                const SizedBox(width: 12),
                Expanded(child: Text(label, style: TextStyle(color: color))),
              ],
            );
          },
        ),
      );

  Widget _profile() => BlocBuilder<AuthBloc, AuthState>(
        builder: (context, state) {
          final user = state is Authenticated ? state.user : null;
          final name = user?.username ?? 'Sign in';
          final route = user == null ? '/login' : '/settings';

          return Padding(
            padding: const EdgeInsets.all(8),
            child: ListTile(
              minTileHeight: 48,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              contentPadding:
                  const EdgeInsetsDirectional.only(start: 8, end: 0),
              leading: CircleAvatar(
                backgroundColor: WorkspacePalette.mint,
                foregroundColor: WorkspacePalette.ink,
                child: Text(name.characters.firstOrNull?.toUpperCase() ?? '?'),
              ),
              title: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700),
              ),
              subtitle: user == null
                  ? null
                  : Text(
                      user.email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: WorkspacePalette.sidebarMuted, fontSize: 12),
                    ),
              trailing: IconButton(
                tooltip: 'Settings',
                icon: const Icon(Icons.settings_outlined,
                    color: WorkspacePalette.sidebarMuted),
                onPressed: () => _open('/settings'),
              ),
              onTap: () => _open(route),
            ),
          );
        },
      );
}
