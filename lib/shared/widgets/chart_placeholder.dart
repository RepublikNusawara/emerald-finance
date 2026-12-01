import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/i18n/locale_controller.dart';

enum ChartPlaceholderType { bar, line, donut }

/// Ghosted chart skeleton shown until real data exists.
/// It deliberately draws NO values — only neutral shapes and a label.
class ChartPlaceholder extends StatelessWidget {
  const ChartPlaceholder({
    super.key,
    this.type = ChartPlaceholderType.bar,
    this.height = 180,
    this.label,
  });

  final ChartPlaceholderType type;
  final double height;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      height: height,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _GhostChartPainter(
                type: type,
                ghost: p.border,
                accent: context.colors.primary.withAlpha(45),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs + 2,
            ),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: p.border),
            ),
            child: Text(
              label ?? context.s.noDataYet,
              style: context.text.labelMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _GhostChartPainter extends CustomPainter {
  _GhostChartPainter({
    required this.type,
    required this.ghost,
    required this.accent,
  });

  final ChartPlaceholderType type;
  final Color ghost;
  final Color accent;

  // Fixed decorative silhouette (not data).
  static const _shape = [0.35, 0.55, 0.42, 0.7, 0.5, 0.82, 0.6];

  @override
  void paint(Canvas canvas, Size size) {
    switch (type) {
      case ChartPlaceholderType.bar:
        _paintGrid(canvas, size);
        _paintBars(canvas, size);
      case ChartPlaceholderType.line:
        _paintGrid(canvas, size);
        _paintLine(canvas, size);
      case ChartPlaceholderType.donut:
        _paintDonut(canvas, size);
    }
  }

  void _paintGrid(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = ghost
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = size.height * (i / 3);
      var x = 0.0;
      while (x < size.width) {
        canvas.drawLine(Offset(x, y), Offset(x + 4, y), paint);
        x += 8;
      }
    }
  }

  void _paintBars(Canvas canvas, Size size) {
    final n = _shape.length;
    final slot = size.width / n;
    final w = slot * 0.42;
    final paint = Paint()..color = accent;
    for (var i = 0; i < n; i++) {
      final h = size.height * _shape[i] * 0.85;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(i * slot + (slot - w) / 2, size.height - h, w, h),
        const Radius.circular(6),
      );
      canvas.drawRRect(rect, paint);
    }
  }

  void _paintLine(Canvas canvas, Size size) {
    final n = _shape.length;
    final path = Path();
    for (var i = 0; i < n; i++) {
      final x = size.width * (i / (n - 1));
      final y = size.height * (1 - _shape[i] * 0.85);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        final px = size.width * ((i - 1) / (n - 1));
        final py = size.height * (1 - _shape[i - 1] * 0.85);
        final cx = (px + x) / 2;
        path.cubicTo(cx, py, cx, y, x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  void _paintDonut(Canvas canvas, Size size) {
    final r = math.min(size.width, size.height) / 2 - 8;
    final center = size.center(Offset.zero);
    final rect = Rect.fromCircle(center: center, radius: r);
    final stroke = r * 0.28;
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = ghost
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 0.9,
      false,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _GhostChartPainter old) =>
      old.type != type || old.ghost != ghost || old.accent != accent;
}
