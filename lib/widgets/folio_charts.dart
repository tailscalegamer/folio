import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

import '../theme/folio_theme.dart';

class MonthlyBarChart extends StatelessWidget {
  const MonthlyBarChart({
    super.key,
    required this.values,
    this.labels = const ['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'],
    this.height = 170,
  });

  final List<double> values;
  final List<String> labels;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    final maxVal = values.isEmpty ? 0.0 : values.reduce(math.max);
    final peakIdx = maxVal > 0 ? values.indexOf(maxVal) : -1;

    return SizedBox(
      height: height,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(values.length, (i) {
          final ratio = maxVal <= 0 ? 0.04 : (values[i] / maxVal).clamp(0.05, 1.0);
          final isPeak = i == peakIdx;
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (isPeak)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        values[i].round().toString(),
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color: c.terracotta,
                        ),
                      ),
                    ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: FractionallySizedBox(
                        heightFactor: ratio,
                        widthFactor: 0.78,
                        child: Container(
                          decoration: BoxDecoration(
                            color: maxVal <= 0
                                ? c.surfaceMuted
                                : (isPeak
                                    ? c.terracotta
                                    : c.forest.withValues(alpha: 0.78)),
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
                              bottom: Radius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    labels[i % labels.length],
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: isPeak ? FontWeight.w700 : FontWeight.w500,
                      color: isPeak ? c.ink : c.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class DonutSegment {
  const DonutSegment({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;
}

class DonutBreakdownChart extends StatelessWidget {
  const DonutBreakdownChart({
    super.key,
    required this.segments,
    this.centerTitle = '',
    this.centerSubtitle = '',
  });

  final List<DonutSegment> segments;
  final String centerTitle;
  final String centerSubtitle;

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    final total = segments.fold<double>(0, (sum, s) => sum + s.value);

    return Row(
      children: [
        SizedBox(
          width: 126,
          height: 126,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: const Size(126, 126),
                painter: _DonutPainter(
                  segments: segments,
                  total: total == 0 ? 1 : total,
                  trackColor: c.surfaceMuted,
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    centerTitle,
                    style: FolioTheme.editorialSerif.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: c.ink,
                    ),
                  ),
                  if (centerSubtitle.isNotEmpty)
                    Text(
                      centerSubtitle,
                      style: TextStyle(fontSize: 11, color: c.inkMuted),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 20),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: segments.map((seg) {
              final pct = total == 0 ? 0 : (seg.value / total * 100).round();
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: seg.color,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        seg.label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                    ),
                    Text(
                      '${seg.value.round()} ($pct%)',
                      style: TextStyle(fontSize: 12.5, color: c.inkMuted),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.segments,
    required this.total,
    required this.trackColor,
  });

  final List<DonutSegment> segments;
  final double total;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const strokeWidth = 17.0;
    final radius = (size.width - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );

    double startAngle = -math.pi / 2;
    const gap = 0.06;
    for (final seg in segments) {
      if (seg.value <= 0) continue;
      final sweep = (seg.value / total) * 2 * math.pi;
      final drawSweep = math.max(0.02, sweep - gap);
      canvas.drawArc(
        rect,
        startAngle + gap / 2,
        drawSweep,
        false,
        Paint()
          ..color = seg.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.butt,
      );
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.total != total;
}

class StreakHeatmap extends StatelessWidget {
  const StreakHeatmap({super.key, required this.dailyMinutes});

  final List<int> dailyMinutes;

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    const columns = 10;
    const rows = 7;

    Color cellColor(int mins) {
      if (mins <= 0) return c.surfaceMuted;
      if (mins < 25) return c.forest.withValues(alpha: 0.28);
      if (mins < 45) return c.forest.withValues(alpha: 0.54);
      if (mins < 60) return c.forest.withValues(alpha: 0.78);
      return c.forest;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final spacing = 5.0;
        final cellSize =
            ((constraints.maxWidth - (columns - 1) * spacing) / columns)
                .clamp(12.0, 28.0);
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(columns, (col) {
            return Column(
              children: List.generate(rows, (row) {
                final idx = col * rows + row;
                final mins = idx < dailyMinutes.length ? dailyMinutes[idx] : 0;
                return Padding(
                  padding: EdgeInsets.only(bottom: row < rows - 1 ? spacing : 0),
                  child: Tooltip(
                    message: mins == 0 ? 'Rest day' : '$mins min read',
                    child: Container(
                      width: cellSize,
                      height: cellSize,
                      decoration: BoxDecoration(
                        color: cellColor(mins),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                );
              }),
            );
          }),
        );
      },
    );
  }
}
