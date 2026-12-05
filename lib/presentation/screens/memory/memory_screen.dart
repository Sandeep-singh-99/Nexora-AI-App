import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/workspace_palette.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../core/utils/haptic_utils.dart';
import '../../../domain/entities/memory_entity.dart';
import '../../blocs/memory/memory_bloc.dart';
import 'memory_graph.dart';

class MemoryScreen extends StatefulWidget {
  const MemoryScreen({super.key});

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

enum _MemoryView { library, graph }

class _MemoryScreenState extends State<MemoryScreen> {
  final _search = TextEditingController();
  _MemoryView _view = _MemoryView.library;
  String? _category;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _load() => context.read<MemoryBloc>().add(const LoadMemories());

  void _loadGraph() => context.read<MemoryBloc>().add(LoadKnowledgeGraphEvent());

  Future<void> _addMemory(BuildContext dialogContext) async {
    HapticUtils.lightImpact();
    final result = await showDialog<CreateMemoryEvent>(
      context: dialogContext,
      builder: (_) => const _AddMemoryDialog(),
    );
    if (result == null || !mounted) return;
    HapticUtils.mediumImpact();
    setState(() {
      _view = _MemoryView.library;
      _category = null;
      _search.clear();
    });
    context.read<MemoryBloc>().add(result);
  }

  Future<void> _deleteMemory(MemoryEntity memory) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Delete memory?'),
        content: const Text(
          'Nexora will stop using this memory in future chats.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.colors.dangerFill,
              foregroundColor: context.colors.textPrimary,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete memory'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) {
      HapticUtils.mediumImpact();
      context.read<MemoryBloc>().add(DeleteMemoryEvent(memory.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = WorkspacePalette.accent(colors);
    final isGraph = _view == _MemoryView.graph;
    final screenTheme = Theme.of(context).copyWith(
      inputDecorationTheme: Theme.of(context).inputDecorationTheme.copyWith(
            fillColor: colors.card,
            hintStyle: TextStyle(color: colors.textSecondary),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: accent, width: 2),
            ),
          ),
    );

    return Theme(
      data: screenTheme,
      child: Scaffold(
        backgroundColor: WorkspacePalette.canvas(colors),
        appBar: AppBar(
          backgroundColor: colors.card,
          shape: Border(bottom: BorderSide(color: colors.border)),
          leading: IconButton(
            tooltip: 'Back to chat',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else {
                context.go('/chat');
              }
            },
          ),
          title: Text(
            'Memory',
            style: TextStyle(
              fontFamily: screenTheme.textTheme.bodyMedium?.fontFamily,
            ),
          ),
          actions: [
            if (!isGraph)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 16),
                child: BlocBuilder<MemoryBloc, MemoryState>(
                  builder: (context, state) {
                    final onPressed = state is MemoryLoaded
                        ? () => _addMemory(context)
                        : null;
                    if (MediaQuery.sizeOf(context).width < 400 &&
                        MediaQuery.textScalerOf(context).scale(14) > 22) {
                      return IconButton.filled(
                        tooltip: 'Add memory',
                        style: IconButton.styleFrom(
                          backgroundColor: colors.button,
                          foregroundColor: colors.textPrimary,
                        ),
                        onPressed: onPressed,
                        icon: const Icon(Icons.add_rounded),
                      );
                    }
                    return FilledButton.icon(
                      onPressed: onPressed,
                      icon: const Icon(Icons.add_rounded, size: 20),
                      label: const Text('Add memory'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: LayoutBuilder(
            builder: (context, viewport) {
              final inset = viewport.maxWidth < 620 ? 16.0 : 32.0;
              final gutter = isGraph
                  ? inset
                  : ((viewport.maxWidth - 1080) / 2)
                      .clamp(inset, double.infinity)
                      .toDouble();

              return BlocConsumer<MemoryBloc, MemoryState>(
                listenWhen: (previous, current) =>
                    current is MemoryLoaded &&
                    (previous is! MemoryLoaded ||
                        !identical(previous.memories, current.memories)),
                listener: (_, __) {
                  if (_view == _MemoryView.graph) _loadGraph();
                },
                builder: (context, state) => CustomScrollView(
                  key: PageStorageKey(_view),
                  physics: isGraph &&
                          state is MemoryLoaded &&
                          state.graph?.nodes.isNotEmpty == true
                      ? const NeverScrollableScrollPhysics()
                      : null,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    if (!isGraph)
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(gutter, 22, gutter, 0),
                        sliver: SliverToBoxAdapter(
                          child: _MemoryOverview(
                            state: state is MemoryLoaded ? state : null,
                            compact: MediaQuery.sizeOf(context).height < 500,
                          ),
                        ),
                      ),
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(gutter, 20, gutter, 16),
                      sliver: SliverToBoxAdapter(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: SizedBox(
                            width: 436,
                            child: SegmentedButton<_MemoryView>(
                              showSelectedIcon: false,
                              style: ButtonStyle(
                                minimumSize:
                                    const WidgetStatePropertyAll(Size(48, 52)),
                                foregroundColor:
                                    WidgetStateProperty.resolveWith(
                                  (states) =>
                                      states.contains(WidgetState.selected)
                                          ? accent
                                          : colors.textSecondary,
                                ),
                                backgroundColor:
                                    WidgetStateProperty.resolveWith(
                                  (states) =>
                                      states.contains(WidgetState.selected)
                                          ? WorkspacePalette.tint(colors)
                                          : colors.card,
                                ),
                                side: WidgetStatePropertyAll(
                                    BorderSide(color: colors.border)),
                                shape: WidgetStatePropertyAll(
                                  RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                              segments: const [
                                ButtonSegment(
                                  value: _MemoryView.library,
                                  label: Text('Library',
                                      textAlign: TextAlign.center),
                                  icon:
                                      Icon(Icons.bookmarks_outlined, size: 19),
                                ),
                                ButtonSegment(
                                  value: _MemoryView.graph,
                                  label: Text('Graph',
                                      textAlign: TextAlign.center),
                                  icon: Icon(Icons.hub_outlined, size: 19),
                                ),
                              ],
                              selected: {_view},
                              onSelectionChanged: (view) {
                                FocusScope.of(context).unfocus();
                                HapticUtils.selectionClick();
                                setState(() => _view = view.single);
                                if (_view == _MemoryView.graph) _loadGraph();
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(
                          gutter, 0, gutter, isGraph ? 0 : 24),
                      sliver: switch (state) {
                        MemoryLoaded() when _view == _MemoryView.library =>
                          _library(
                              context, state, viewport.maxWidth - gutter * 2),
                        MemoryLoaded(isGraphLoading: true) =>
                          const SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.all(32),
                              child: Center(
                                child: CircularProgressIndicator(
                                    semanticsLabel: 'Loading knowledge graph'),
                              ),
                            ),
                          ),
                        MemoryLoaded(:final graph)
                            when graph != null && graph.nodes.isNotEmpty =>
                          SliverFillRemaining(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 16),
                              child: MemoryGraph(graph: graph),
                            ),
                          ),
                        MemoryLoaded() => SliverToBoxAdapter(
                            child: state.graph == null
                                ? _MemoryNotice(
                                    icon: Icons.cloud_off_outlined,
                                    title: 'Graph unavailable',
                                    description:
                                        'The knowledge graph could not be loaded.',
                                    action: TextButton(
                                        onPressed: _loadGraph,
                                        child: const Text('Try again')),
                                  )
                                : const _MemoryNotice(
                                    icon: Icons.hub_outlined,
                                    title: 'No connections yet',
                                    description:
                                        'Topics and connections from your chats will appear here.',
                                  ),
                          ),
                        MemoryError() => SliverToBoxAdapter(
                            child: _MemoryNotice(
                              icon: Icons.error_outline_rounded,
                              title: 'Something went wrong',
                              description: state.message,
                              action: TextButton(
                                  onPressed: _load,
                                  child: const Text('Reload memory')),
                            ),
                          ),
                        _ => const SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.all(32),
                              child: Center(
                                child: CircularProgressIndicator(
                                    semanticsLabel: 'Loading memory'),
                              ),
                            ),
                          ),
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _library(BuildContext context, MemoryLoaded state, double width) {
    final colors = context.colors;
    final query = _search.text.trim().toLowerCase();
    final categories = <String, String>{};
    for (final memory in state.memories) {
      if (memory.category.trim().isNotEmpty) {
        categories.putIfAbsent(
            memory.category.toLowerCase(), () => memory.category);
      }
    }
    final category = categories.containsKey(_category) ? _category : null;
    final memories = state.memories.where((item) {
      final key = item.category.toLowerCase();
      return (category == null || key == category) &&
          (item.content.toLowerCase().contains(query) || key.contains(query));
    }).toList();
    final columns = width >= 740 ? 2 : 1;

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search memories',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => setState(_search.clear),
                        ),
                ),
              ),
              if (categories.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 2,
                  children: [
                    _categoryChip('All memories', null, category),
                    for (final entry in categories.entries)
                      _categoryChip(entry.value, entry.key, category),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Semantics(
                  header: true,
                  child: Text(
                    '${memories.length} ${memories.length == 1 ? 'memory' : 'memories'}',
                    style: TextStyle(
                      color: colors.textSecondary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (memories.isEmpty)
          SliverToBoxAdapter(
            child: state.memories.isEmpty
                ? _MemoryNotice(
                    icon: Icons.bookmark_add_outlined,
                    title: 'No saved memories',
                    description:
                        'Save a preference or fact you want Nexora to remember.',
                    action: TextButton(
                        onPressed: () => _addMemory(context),
                        child: const Text('Add your first memory')),
                  )
                : _MemoryNotice(
                    icon: Icons.search_off_rounded,
                    title: 'No matching memories',
                    description: 'Try another search or category.',
                    action: TextButton(
                      onPressed: () => setState(() {
                        _search.clear();
                        _category = null;
                      }),
                      child: const Text('Clear filters'),
                    ),
                  ),
          )
        else
          SliverList.builder(
            itemCount: (memories.length + columns - 1) ~/ columns,
            itemBuilder: (context, row) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int col = 0; col < columns; col++) ...[
                    if (col > 0) const SizedBox(width: 14),
                    Expanded(
                      child: switch (row * columns + col) {
                        final index when index < memories.length => _MemoryCard(
                            key: ValueKey(memories[index].id),
                            memory: memories[index],
                            onDelete: () => _deleteMemory(memories[index]),
                          ),
                        _ => const SizedBox.shrink(),
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _categoryChip(String label, String? key, String? selected) {
    final colors = context.colors;
    final isSelected = key == selected;
    final accent = WorkspacePalette.accent(colors);

    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      selectedColor: WorkspacePalette.tint(colors),
      checkmarkColor: accent,
      backgroundColor: colors.card,
      side: BorderSide(color: isSelected ? accent : colors.border),
      labelStyle: TextStyle(
        color: isSelected ? accent : colors.textSecondary,
        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
      ),
      onSelected: (_) {
        HapticUtils.selectionClick();
        setState(() => _category = isSelected ? null : key);
      },
    );
  }
}

class _MemoryOverview extends StatelessWidget {
  const _MemoryOverview({required this.state, required this.compact});

  final MemoryLoaded? state;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final memoryCount = state?.memories.length;
    final nodeCount = state?.graph?.nodes.length;

    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: ColoredBox(
        color: WorkspacePalette.sidebarBackground(colors),
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _MemoryOrbits(colors.textSecondary)),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                  24, compact ? 16 : 22, 24, compact ? 16 : 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!compact) ...[
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.button,
                        borderRadius: const BorderRadius.all(Radius.circular(11)),
                      ),
                      child: SizedBox.square(
                        dimension: 40,
                        child: Icon(Icons.bookmarks_outlined,
                            color: colors.textPrimary, size: 21),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  Semantics(
                    header: true,
                    child: Text(
                      'What Nexora remembers',
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: compact ? 24 : 29,
                        height: 1.12,
                        letterSpacing: -.7,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 450),
                    child: Text(
                      'Manage the facts and preferences Nexora uses across chats.',
                      style: TextStyle(
                        color: colors.textSecondary,
                        fontSize: 14,
                        height: 1.45,
                      ),
                    ),
                  ),
                  if (memoryCount != null) ...[
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 16,
                      runSpacing: 6,
                      children: [
                        _count(Icons.bookmark_outline_rounded,
                            '$memoryCount saved', colors.textSecondary),
                        if (nodeCount != null)
                          _count(Icons.hub_outlined,
                              '$nodeCount ${nodeCount == 1 ? 'graph node' : 'graph nodes'}',
                              colors.textSecondary),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _count(IconData icon, String label, Color color) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      );
}

class _MemoryOrbits extends CustomPainter {
  const _MemoryOrbits(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center =
        Offset(size.width - (size.width >= 620 ? 110 : 12), size.height * .48);
    final detail = size.width >= 620;
    final paint = Paint()
      ..color = color.withValues(alpha: detail ? .20 : .10)
      ..style = PaintingStyle.stroke;
    for (final radius in [40.0, 64.0, 90.0, 116.0]) {
      canvas.drawCircle(center, radius, paint);
    }
    for (final offset in [
      const Offset(-56, -31),
      const Offset(18, -88),
      const Offset(28, 28)
    ]) {
      final point = center + offset;
      canvas.drawLine(center, point, paint);
      canvas.drawCircle(point, 4, paint);
    }
  }

  @override
  bool shouldRepaint(_MemoryOrbits oldDelegate) => color != oldDelegate.color;
}

class _MemoryCard extends StatelessWidget {
  const _MemoryCard({super.key, required this.memory, required this.onDelete});

  final MemoryEntity memory;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.card,
        border: Border.all(color: colors.borderSubtle),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 5, 6, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    runSpacing: 5,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: WorkspacePalette.tint(colors),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 5),
                          child: Text(
                            memory.category.isEmpty
                                ? 'General'
                                : memory.category,
                            style: TextStyle(
                              color: WorkspacePalette.accent(colors),
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      Text(
                        DateHelpers.formatShortDate(memory.createdAt.toLocal()),
                        style: TextStyle(
                            color: colors.textSecondary, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, size: 20),
                  color: colors.textSecondary,
                  tooltip: 'Delete memory',
                  onPressed: onDelete,
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 10),
              child: Text(
                memory.content,
                style: TextStyle(
                    color: colors.textPrimary, fontSize: 15, height: 1.5),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MemoryNotice extends StatelessWidget {
  const _MemoryNotice({
    required this.icon,
    required this.title,
    required this.description,
    this.action,
  });

  final IconData icon;
  final String title;
  final String description;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colors.card,
        border: Border.all(color: colors.borderSubtle),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(icon, size: 30, color: WorkspacePalette.accent(colors)),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
                color: colors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.textSecondary),
          ),
          if (action != null) ...[
            const SizedBox(height: 5),
            action!,
          ],
        ],
      ),
    );
  }
}

class _AddMemoryDialog extends StatefulWidget {
  const _AddMemoryDialog();

  @override
  State<_AddMemoryDialog> createState() => _AddMemoryDialogState();
}

class _AddMemoryDialogState extends State<_AddMemoryDialog> {
  final _form = GlobalKey<FormState>();
  final _content = TextEditingController();
  final _category = TextEditingController(text: 'General');

  @override
  void dispose() {
    _content.dispose();
    _category.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final category = _category.text.trim();
    Navigator.pop(
      context,
      CreateMemoryEvent(
        content: _content.text.trim(),
        category: category.isEmpty ? 'General' : category,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Add a memory'),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _content,
                minLines: 2,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'What should Nexora remember?',
                  hintText: 'I prefer concise summaries.',
                  alignLabelWithHint: true,
                ),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a fact or preference'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _category,
                textInputAction: TextInputAction.done,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Category'),
                onFieldSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        FilledButton(onPressed: _submit, child: const Text('Save memory')),
      ],
    );
  }
}
