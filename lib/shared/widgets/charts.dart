import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_palette.dart';
import '../../core/theme/app_spacing.dart';

/// One named data series.
class ChartSeries {
  const ChartSeries({
    required this.name,
    required this.color,
    required this.values,
  });

  final String name;
  final Color color;
  final List<double> values;
}

typedef ValueFormatter = String Function(double value);

double _niceCeil(double v) {
  if (v <= 0) return 1;
  final exp = math.pow(10, (math.log(v) / math.ln10).floor()).toDouble();
  final f = v / exp;
  final nf = f <= 1 ? 1 : f <= 2 ? 2 : f <= 2.5 ? 2.5 : f <= 5 ? 5 : 10;
  return nf * exp;
}

/// Small legend row: colored mark + name (text stays in text color).
class ChartLegend extends StatelessWidget {
  const ChartLegend({super.key, required this.series});

  final List<ChartSeries> series;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.lg,
      runSpacing: AppSpacing.xs,
      children: [
        for (final s in series)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: s.color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 6),
              Text(s.name, style: context.text.labelMedium),
            ],
          ),
      ],
    );
  }
}

/// Tooltip card shown above a selected point/bar.
class _Tooltip extends StatelessWidget {
  const _Tooltip({required this.title, required this.rows});

  final String title;
  final List<(Color?, String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: AppRadius.smAll,
        border: Border.all(color: p.border),
        boxShadow: AppShadows.soft(context),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: context.text.labelSmall),
          const SizedBox(height: 4),
          for (final r in rows)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (r.$1 != null) ...[
                  Container(
                    width: 8,
                    height: 8,
                    decoration:
                        BoxDecoration(color: r.$1, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 6),
                ],
                Text('${r.$2}  ', style: context.text.bodySmall),
                Text(r.$3,
                    style: context.text.labelLarge
                        ?.copyWith(fontFeatures: const [])),
              ],
            ),
        ],
      ),
    );
  }
}

/// Shared layout for x-indexed charts: hit-testing + tooltip placement.
class _IndexedChart extends StatefulWidget {
  const _IndexedChart({
    required this.count,
    required this.height,
    required this.painterBuilder,
    required this.tooltipBuilder,
    required this.semanticLabel,
  });

  final int count;
  final double height;
  final CustomPainter Function(int? selected, Color grid, Color text)
      painterBuilder;
  final Widget Function(int index) tooltipBuilder;
  final String semanticLabel;

  static const double leftAxis = 44;
  static const double bottomAxis = 22;

  @override
  State<_IndexedChart> createState() => _IndexedChartState();
}

class _IndexedChartState extends State<_IndexedChart> {
  int? _selected;

  void _hit(Offset pos, double width) {
    final plotW = width - _IndexedChart.leftAxis;
    final x = pos.dx - _IndexedChart.leftAxis;
    if (x < 0 || widget.count == 0) return;
    final i = (x / plotW * widget.count).floor().clamp(0, widget.count - 1);
    setState(() => _selected = _selected == i ? null : i);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      label: widget.semanticLabel,
      child: SizedBox(
        height: widget.height,
        child: LayoutBuilder(
          builder: (context, c) {
            final plotW = c.maxWidth - _IndexedChart.leftAxis;
            final slot = widget.count == 0 ? 0.0 : plotW / widget.count;
            final sel = _selected;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => _hit(d.localPosition, c.maxWidth),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: widget.painterBuilder(
                          sel, p.border, p.textTertiary),
                    ),
                  ),
                  if (sel != null)
                    Positioned(
                      top: 0,
                      left: (_IndexedChart.leftAxis + slot * (sel + 0.5) - 90)
                          .clamp(0.0, math.max(0.0, c.maxWidth - 180)),
                      width: 180,
                      child: Center(child: widget.tooltipBuilder(sel)),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Paints y gridlines + labels and x labels; returns the plot rect.
Rect _paintAxes(
  Canvas canvas,
  Size size, {
  required double minV,
  required double maxV,
  required List<String> xLabels,
  required ValueFormatter axisFormat,
  required Color grid,
  required Color text,
  int? selected,
}) {
  final plot = Rect.fromLTRB(
    _IndexedChart.leftAxis,
    8,
    size.width,
    size.height - _IndexedChart.bottomAxis,
  );
  final gridPaint = Paint()
    ..color = grid.withAlpha(150)
    ..strokeWidth = 1;
  const ticks = 3;
  for (var i = 0; i <= ticks; i++) {
    final v = minV + (maxV - minV) * i / ticks;
    final y = plot.bottom - plot.height * i / ticks;
    canvas.drawLine(Offset(plot.left, y), Offset(plot.right, y), gridPaint);
    final tp = TextPainter(
      text: TextSpan(
        text: axisFormat(v),
        style: TextStyle(color: text, fontSize: 10),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: _IndexedChart.leftAxis - 6);
    tp.paint(canvas, Offset(plot.left - tp.width - 6, y - tp.height / 2));
  }
  final n = xLabels.length;
  if (n > 0) {
    final slot = plot.width / n;
    // Thin out labels when crowded.
    final every = n > 8 ? 2 : 1;
    for (var i = 0; i < n; i++) {
      if (i % every != 0 && i != selected) continue;
      final tp = TextPainter(
        text: TextSpan(
          text: xLabels[i],
          style: TextStyle(
            color: text,
            fontSize: 10,
            fontWeight: i == selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: math.max(slot * every, 24));
      tp.paint(
        canvas,
        Offset(plot.left + slot * (i + 0.5) - tp.width / 2, plot.bottom + 6),
      );
    }
  }
  return plot;
}

// ======================================================================= Bars

/// Vertical bars; 1 series = simple bars, 2+ = grouped bars.
class BarChart extends StatelessWidget {
  const BarChart({
    super.key,
    required this.labels,
    required this.series,
    required this.valueFormat,
    required this.axisFormat,
    this.tooltipTitles,
    this.height = 180,
    this.semanticLabel = '',
  });

  final List<String> labels;
  final List<String>? tooltipTitles;
  final List<ChartSeries> series;
  final ValueFormatter valueFormat;
  final ValueFormatter axisFormat;
  final double height;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return _IndexedChart(
      count: labels.length,
      height: height,
      semanticLabel: semanticLabel,
      painterBuilder: (sel, grid, text) => _BarPainter(
        labels: labels,
        series: series,
        axisFormat: axisFormat,
        grid: grid,
        text: text,
        selected: sel,
        surface: context.palette.surface,
      ),
      tooltipBuilder: (i) => _Tooltip(
        title: (tooltipTitles ?? labels)[i],
        rows: [
          for (final s in series)
            (series.length > 1 ? s.color : null, s.name, valueFormat(s.values[i])),
        ],
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.labels,
    required this.series,
    required this.axisFormat,
    required this.grid,
    required this.text,
    required this.selected,
    required this.surface,
  });

  final List<String> labels;
  final List<ChartSeries> series;
  final ValueFormatter axisFormat;
  final Color grid;
  final Color text;
  final int? selected;
  final Color surface;

  @override
  void paint(Canvas canvas, Size size) {
    var maxV = 0.0;
    for (final s in series) {
      for (final v in s.values) {
        maxV = math.max(maxV, v);
      }
    }
    maxV = _niceCeil(maxV);
    final plot = _paintAxes(canvas, size,
        minV: 0,
        maxV: maxV,
        xLabels: labels,
        axisFormat: axisFormat,
        grid: grid,
        text: text,
        selected: selected);
    final n = labels.length;
    if (n == 0) return;
    final slot = plot.width / n;
    final k = series.length;
    const gap = 2.0;
    final barW = math.min(18.0, (slot * 0.64 - gap * (k - 1)) / k);
    final groupW = barW * k + gap * (k - 1);

    if (selected != null) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(plot.left + slot * selected!, plot.top, slot, plot.height),
          const Radius.circular(6),
        ),
        Paint()..color = grid.withAlpha(70),
      );
    }

    for (var i = 0; i < n; i++) {
      final x0 = plot.left + slot * i + (slot - groupW) / 2;
      for (var j = 0; j < k; j++) {
        final v = series[j].values[i];
        if (v <= 0) continue;
        final h = math.max(2.0, plot.height * v / maxV);
        final rect = Rect.fromLTWH(
            x0 + j * (barW + gap), plot.bottom - h, barW, h);
        final dim = selected != null && selected != i;
        canvas.drawRRect(
          RRect.fromRectAndCorners(
            rect,
            topLeft: const Radius.circular(4),
            topRight: const Radius.circular(4),
          ),
          Paint()..color = dim ? series[j].color.withAlpha(110) : series[j].color,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BarPainter old) =>
      old.selected != selected ||
      old.series != series ||
      old.labels != labels ||
      old.grid != grid;
}

// ======================================================================= Line

/// Single-series line with a zero baseline (supports negative values).
class LineChart extends StatelessWidget {
  const LineChart({
    super.key,
    required this.labels,
    required this.series,
    required this.valueFormat,
    required this.axisFormat,
    this.tooltipTitles,
    this.height = 180,
    this.semanticLabel = '',
  });

  final List<String> labels;
  final List<String>? tooltipTitles;
  final ChartSeries series;
  final ValueFormatter valueFormat;
  final ValueFormatter axisFormat;
  final double height;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return _IndexedChart(
      count: labels.length,
      height: height,
      semanticLabel: semanticLabel,
      painterBuilder: (sel, grid, text) => _LinePainter(
        labels: labels,
        series: series,
        axisFormat: axisFormat,
        grid: grid,
        text: text,
        selected: sel,
        surface: context.palette.surface,
      ),
      tooltipBuilder: (i) => _Tooltip(
        title: (tooltipTitles ?? labels)[i],
        rows: [(null, series.name, valueFormat(series.values[i]))],
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter({
    required this.labels,
    required this.series,
    required this.axisFormat,
    required this.grid,
    required this.text,
    required this.selected,
    required this.surface,
  });

  final List<String> labels;
  final ChartSeries series;
  final ValueFormatter axisFormat;
  final Color grid;
  final Color text;
  final int? selected;
  final Color surface;

  @override
  void paint(Canvas canvas, Size size) {
    final vals = series.values;
    var hi = 0.0, lo = 0.0;
    for (final v in vals) {
      hi = math.max(hi, v);
      lo = math.min(lo, v);
    }
    hi = hi > 0 ? _niceCeil(hi) : 0;
    lo = lo < 0 ? -_niceCeil(-lo) : 0;
    if (hi == 0 && lo == 0) hi = 1;
    final plot = _paintAxes(canvas, size,
        minV: lo,
        maxV: hi,
        xLabels: labels,
        axisFormat: axisFormat,
        grid: grid,
        text: text,
        selected: selected);
    final n = vals.length;
    if (n == 0) return;
    final slot = plot.width / n;
    double y(double v) => plot.bottom - plot.height * (v - lo) / (hi - lo);
    Offset pt(int i) => Offset(plot.left + slot * (i + 0.5), y(vals[i]));

    // Zero baseline.
    if (lo < 0) {
      canvas.drawLine(
        Offset(plot.left, y(0)),
        Offset(plot.right, y(0)),
        Paint()
          ..color = text.withAlpha(160)
          ..strokeWidth = 1,
      );
    }

    final path = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 1; i < n; i++) {
      final a = pt(i - 1), b = pt(i);
      final cx = (a.dx + b.dx) / 2;
      path.cubicTo(cx, a.dy, cx, b.dy, b.dx, b.dy);
    }
    final area = Path.from(path)
      ..lineTo(pt(n - 1).dx, y(0))
      ..lineTo(pt(0).dx, y(0))
      ..close();
    canvas.drawPath(area, Paint()..color = series.color.withAlpha(28));
    canvas.drawPath(
      path,
      Paint()
        ..color = series.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );

    if (selected != null) {
      final p = pt(selected!);
      canvas.drawLine(
        Offset(p.dx, plot.top),
        Offset(p.dx, plot.bottom),
        Paint()
          ..color = grid
          ..strokeWidth = 1,
      );
      canvas.drawCircle(p, 6, Paint()..color = surface);
      canvas.drawCircle(p, 4.5, Paint()..color = series.color);
    }
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) =>
      old.selected != selected || old.series != series || old.grid != grid;
}

// ====================================================================== Donut

class DonutSegment {
  const DonutSegment(this.value, this.color);
  final double value;
  final Color color;
}

/// Donut with 2px surface gaps between segments and a center label.
class DonutChart extends StatelessWidget {
  const DonutChart({
    super.key,
    required this.segments,
    required this.center,
    this.size = 168,
    this.semanticLabel = '',
  });

  final List<DonutSegment> segments;
  final Widget center;
  final double size;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticLabel,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size.square(size),
              painter: _DonutPainter(
                segments,
                context.palette.surface,
                context.palette.border,
              ),
            ),
            Padding(
              padding: EdgeInsets.all(size * 0.2),
              child: FittedBox(child: center),
            ),
          ],
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.segments, this.surface, this.empty);

  final List<DonutSegment> segments;
  final Color surface;
  final Color empty;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.13;
    final rect = Rect.fromLTWH(
        stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final total = segments.fold<double>(0, (a, s) => a + s.value);
    if (total <= 0) {
      canvas.drawArc(rect, 0, math.pi * 2, false,
          Paint()
            ..color = empty
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke);
      return;
    }
    // 2px gap expressed as an angle on the ring's mid radius.
    final gapAngle =
        segments.length > 1 ? 2 / (rect.width / 2) : 0.0;
    var start = -math.pi / 2;
    for (final s in segments) {
      final sweep = math.pi * 2 * s.value / total;
      final drawn = math.max(0.0, sweep - gapAngle);
      if (drawn > 0) {
        canvas.drawArc(
          rect,
          start + gapAngle / 2,
          drawn,
          false,
          Paint()
            ..color = s.color
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke,
        );
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.segments != segments || old.surface != surface;
}
