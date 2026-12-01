import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/workspace_palette.dart';
import '../../../domain/entities/memory_entity.dart';

class MemoryGraph extends StatefulWidget {
  const MemoryGraph({super.key, required this.graph});

  final KnowledgeGraphEntity graph;

  @override
  State<MemoryGraph> createState() => _MemoryGraphState();
}

class _MemoryGraphState extends State<MemoryGraph> {
  final _transform = TransformationController();
  String? _selectedId;

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _zoom(double multiplier) {
    final current = _transform.value.getMaxScaleOnAxis();
    final factor = (current * multiplier).clamp(.5, 3.0) / current;
    _transform.value = _transform.value.multiplied(
      Matrix4.diagonal3Values(factor, factor, factor),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final nodes = {for (final node in widget.graph.nodes) node.id: node};
    final selected = nodes[_selectedId];
    final edges = widget.graph.edges
        .where((edge) =>
            nodes.containsKey(edge.sourceId) &&
            nodes.containsKey(edge.targetId))
        .toList();
    final radius = BorderRadius.circular(18);

    return ClipRRect(
      borderRadius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.card,
          border: Border.all(color: colors.border),
          borderRadius: radius,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Knowledge graph',
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _zoom(1 / 1.25),
                    tooltip: 'Zoom out',
                    icon: const Icon(Icons.remove_rounded),
                  ),
                  IconButton(
                    onPressed: () => _zoom(1.25),
                    tooltip: 'Zoom in',
                    icon: const Icon(Icons.add_rounded),
                  ),
                  IconButton(
                    onPressed: () => _transform.value = Matrix4.identity(),
                    tooltip: 'Reset graph view',
                    icon: Icon(Icons.center_focus_strong_outlined,
                        color: WorkspacePalette.accent(colors)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) => _buildMap(
                  box.biggest,
                  colors,
                  nodes.values.toList(),
                  edges,
                  selected?.id,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMap(
    Size viewport,
    AppColors colors,
    List<GraphNode> nodes,
    List<GraphEdge> edges,
    String? selectedId,
  ) {
    final tileWidth = math.min(136.0, (viewport.width - 16) * .43);
    final columns = math.max(2, (viewport.width / 156).floor());
    final rows = (nodes.length / columns).ceil();
    final radial = nodes.length <= 4;
    final height =
        radial ? viewport.height : math.max(viewport.height, rows * 94.0);
    final center = Offset(viewport.width / 2, viewport.height / 2);
    final positions = <String, Offset>{};
    for (var index = 0; index < nodes.length; index++) {
      final angle = (index / nodes.length) * math.pi * 2 -
          (nodes.length == 2 ? 0 : math.pi / 2);
      positions[nodes[index].id] = radial
          ? center +
              Offset(
                nodes.length == 1
                    ? 0
                    : math.cos(angle) * (viewport.width - tileWidth - 32) / 2,
                nodes.length == 1
                    ? 0
                    : math.sin(angle) *
                        math.min(103, math.max(0, (viewport.height - 84) / 2)),
              )
          : Offset(
              (index % columns + .5) * viewport.width / columns,
              (index ~/ columns + .5) * height / rows,
            );
    }

    final accent = WorkspacePalette.accent(colors);
    return ClipRect(
      child: ColoredBox(
        color: WorkspacePalette.canvas(colors),
        child: InteractiveViewer(
          transformationController: _transform,
          constrained: false,
          alignment: Alignment.topLeft,
          boundaryMargin: const EdgeInsets.all(100),
          minScale: .5,
          maxScale: 3,
          child: SizedBox(
            width: viewport.width,
            height: height,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _ConnectionPainter(
                      positions: positions,
                      edges: edges,
                      accent: accent,
                      selectedId: selectedId,
                    ),
                  ),
                ),
                for (final node in nodes)
                  Positioned(
                    left: positions[node.id]!.dx - tileWidth / 2,
                    top: positions[node.id]!.dy - 32,
                    width: tileWidth,
                    height: 64,
                    child: _node(node, colors, selectedId == node.id),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _node(GraphNode node, AppColors colors, bool selected) {
    final accent = WorkspacePalette.accent(colors);
    final label = _nodeLabel(node);
    final radius = BorderRadius.circular(12);
    final icon = switch (node.type.toLowerCase()) {
      'person' => Icons.person_outline_rounded,
      'topic' => Icons.tag_rounded,
      'tool' => Icons.build_outlined,
      _ => Icons.circle_outlined,
    };

    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? WorkspacePalette.tint(colors) : colors.card,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: accent.withValues(alpha: selected ? 1 : .45)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _selectedId = selected ? null : node.id),
          child: Tooltip(
            message: label,
            excludeFromSemantics: true,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  Icon(icon, color: accent, size: 16),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: colors.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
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

  String _nodeLabel(GraphNode node) =>
      node.label.isEmpty ? 'Unnamed node' : node.label;
}

class _ConnectionPainter extends CustomPainter {
  const _ConnectionPainter({
    required this.positions,
    required this.edges,
    required this.accent,
    required this.selectedId,
  });

  final Map<String, Offset> positions;
  final List<GraphEdge> edges;
  final Color accent;
  final String? selectedId;

  @override
  void paint(Canvas canvas, Size size) {
    final dots = Paint()..color = accent.withValues(alpha: .19);
    for (double x = 10; x < size.width; x += 20) {
      for (double y = 10; y < size.height; y += 20) {
        canvas.drawCircle(Offset(x, y), .85, dots);
      }
    }
    final line = Paint()..strokeCap = StrokeCap.round;
    for (final edge in edges) {
      final linked = selectedId == edge.sourceId || selectedId == edge.targetId;
      line
        ..color = accent.withValues(
            alpha: linked ? .9 : (selectedId == null ? .53 : .18))
        ..strokeWidth = linked ? 2.2 : 1.4;
      final from = positions[edge.sourceId]!;
      final to = positions[edge.targetId]!;
      if (from == to) {
        line.style = PaintingStyle.stroke;
        canvas.drawCircle(from + const Offset(0, 27), 20, line);
        line.style = PaintingStyle.fill;
      } else {
        canvas.drawLine(from, to, line);
      }
    }
  }

  @override
  bool shouldRepaint(_ConnectionPainter oldDelegate) =>
      oldDelegate.positions != positions ||
      oldDelegate.edges != edges ||
      oldDelegate.selectedId != selectedId ||
      oldDelegate.accent != accent;
}
