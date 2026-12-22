import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

import '../theme/folio_theme.dart';

/// Primary chart on Stats: muted horizontal gridlines, neutral bars, and ONE
/// forest accent highlighting the peak month. Tabular figures throughout.
class MonthlyBarChart extends StatelessWidget {
  const MonthlyBarChart({
    super.key,
    required this.values,
    this.labels = const ['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'],
    this.height = 192,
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
      child: Stack(
        children: [
          // Subtle 3-step horizontal grid behind bars
          Positioned.fill(
            bottom: 24,
            top: 20,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(
                3,
                (_) => Container(height: 1, color: c.divider),
              ),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(values.length, (i) {
              final ratio =
                  maxVal <= 0 ? 0.025 : (values[i] / maxVal).clamp(0.03, 1.0);
              final isPeak = i == peakIdx;
              return Expanded(
                child: Tooltip(
                  message: '${labels[i % labels.length]}: ${values[i].round()} pages eq.',
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        SizedBox(
                          height: 18,
                          child: isPeak
                              ? Text(
                                  values[i].round().toString(),
                                  style: FolioTheme.figureStyle(
                                    color: c.forest,
                                    size: 11,
                                    weight: FontWeight.w500,
                                  ),
                                )
                              : null,
                        ),
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: FractionallySizedBox(
                              heightFactor: ratio,
                              widthFactor: 0.72,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: maxVal <= 0
                                      ? c.surfaceMuted
                                      : (isPeak
                                          ? c.forest
                                          : c.ink.withValues(alpha: 0.14)),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(FolioRadius.xs),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 16,
                          child: Text(
                            labels[i % labels.length],
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isPeak ? FontWeight.w600 : FontWeight.w400,
                              color: isPeak ? c.ink : c.inkMuted,
                              fontFeatures: FolioTheme.tabular,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

class FormatSegment {
  const FormatSegment({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;
}

/// Compact stacked bar + accessible legend (distinct in kind & scale from the
/// primary MonthlyBarChart so Stats maintains clear chart hierarchy).
class StackedFormatBar extends StatelessWidget {
  const StackedFormatBar({super.key, required this.segments});

  final List<FormatSegment> segments;

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    final total = segments.fold<int>(0, (sum, s) => sum + s.value);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(FolioRadius.xs),
          child: SizedBox(
            height: 12,
            width: double.infinity,
            child: total == 0
                ? Container(color: c.surfaceMuted)
                : Row(
                    children: [
                      for (int i = 0; i < segments.length; i++)
                        if (segments[i].value > 0)
                          Expanded(
                            flex: segments[i].value,
                            child: Container(
                              margin: EdgeInsets.only(
                                right: i < segments.length - 1 ? 2 : 0,
                              ),
                              color: segments[i].color,
                            ),
                          ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 16),
        Column(
          children: segments.map((seg) {
            final pct = total == 0 ? 0 : (seg.value / total * 100).round();
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: seg.color,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      seg.label,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w400,
                        color: c.ink,
                      ),
                    ),
                  ),
                  Text(
                    '${seg.value}',
                    style: FolioTheme.figureStyle(
                      color: c.ink,
                      size: 13.5,
                      weight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 40,
                    child: Text(
                      '$pct%',
                      textAlign: TextAlign.right,
                      style: FolioTheme.figureStyle(
                        color: c.inkMuted,
                        size: 12.5,
                        weight: FontWeight.w400,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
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
      if (mins < 25) return c.forest.withValues(alpha: 0.25);
      if (mins < 45) return c.forest.withValues(alpha: 0.50);
      if (mins < 60) return c.forest.withValues(alpha: 0.75);
      return c.forest;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            const spacing = 4.0;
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
                            borderRadius: BorderRadius.circular(FolioRadius.xs),
                          ),
                        ),
                      ),
                    );
                  }),
                );
              }),
            );
          },
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text('Less', style: Theme.of(context).textTheme.labelSmall),
            const SizedBox(width: 6),
            for (final alpha in [0.0, 0.25, 0.5, 0.75, 1.0])
              Container(
                width: 10,
                height: 10,
                margin: const EdgeInsets.only(right: 3),
                decoration: BoxDecoration(
                  color: alpha == 0.0
                      ? c.surfaceMuted
                      : c.forest.withValues(alpha: alpha),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            const SizedBox(width: 3),
            Text('More', style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      ],
    );
  }
}
