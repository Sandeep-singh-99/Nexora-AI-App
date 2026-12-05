import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/workspace_palette.dart';

class AuthBrandPanel extends StatelessWidget {
  const AuthBrandPanel({
    super.key,
    required this.isRegister,
    this.compact = false,
  });

  final bool isRegister;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final brand = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: colors.button,
            borderRadius: const BorderRadius.all(Radius.circular(11)),
          ),
          child: SizedBox.square(
            dimension: 38,
            child: Icon(Icons.auto_awesome_rounded, size: 20, color: colors.textPrimary),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            'Nexora AI',
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 19,
              letterSpacing: -0.4,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(compact ? 18 : 26),
      child: ColoredBox(
        color: WorkspacePalette.sidebarBackground(colors),
        child: Stack(
          children: [
            Positioned.fill(
              child: ExcludeSemantics(
                child: CustomPaint(painter: _OrbitPainter(compact: compact, colors: colors)),
              ),
            ),
            if (compact)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: Align(alignment: Alignment.centerLeft, child: brand),
              )
            else
              Positioned.fill(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(36),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      brand,
                      const SizedBox(height: 50),
                      Text(
                        isRegister
                            ? 'Make room for\nyour next idea.'
                            : 'Pick up where\nyou left off.',
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 46,
                          height: 1.04,
                          letterSpacing: -2,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _OrbitPainter extends CustomPainter {
  const _OrbitPainter({required this.compact, required this.colors});

  final AppColors colors;

  final bool compact;

  @override
  void paint(Canvas canvas, Size size) {
    final orbitColor = colors.info;
    final center = compact
        ? Offset(size.width - 34, size.height * .72)
        : Offset(size.width * .62, size.height * .72);
    final radius =
        compact ? 55.0 : math.min(size.width * .38, size.height * .27);
    final glow = RadialGradient(
      colors: [
        orbitColor.withValues(alpha: compact ? .06 : .14),
        Colors.transparent,
      ],
    );
    final glowBounds = Rect.fromCircle(center: center, radius: radius * 1.55);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = glow.createShader(glowBounds),
    );

    final grid = Paint()..color = orbitColor.withValues(alpha: .075);
    const step = 24.0;
    for (var x = 12.0; x < size.width; x += step) {
      for (var y = 12.0; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1, grid);
      }
    }

    canvas.save();
    canvas.translate(center.dx, center.dy);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var ring = 1; ring <= 4; ring++) {
      stroke.color = orbitColor.withValues(alpha: ring == 4 ? .40 : .20);
      canvas.drawCircle(Offset.zero, radius * ring / 4, stroke);
    }

    final nodes = Paint()..color = orbitColor;
    for (final angle in [-.38, .62, 1.73]) {
      canvas.save();
      canvas.rotate(angle);
      final oval = Rect.fromCenter(
        center: Offset.zero,
        width: radius * 2.18,
        height: radius * .78,
      );
      stroke.color = orbitColor.withValues(alpha: .34);
      canvas.drawOval(oval, stroke);
      canvas.drawCircle(Offset(oval.right, 0), compact ? 2 : 3, nodes);
      canvas.restore();
    }

    final core = Path()
      ..moveTo(0, -radius * .26)
      ..lineTo(radius * .07, -radius * .07)
      ..lineTo(radius * .26, 0)
      ..lineTo(radius * .07, radius * .07)
      ..lineTo(0, radius * .26)
      ..lineTo(-radius * .07, radius * .07)
      ..lineTo(-radius * .26, 0)
      ..lineTo(-radius * .07, -radius * .07)
      ..close();
    canvas.drawPath(core, nodes);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OrbitPainter oldDelegate) =>
      compact != oldDelegate.compact || colors != oldDelegate.colors;
}
