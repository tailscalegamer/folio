import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

import '../theme/folio_theme.dart';

/// Primary chart on Stats: muted horizontal gridlines, neutral bars, and ONE
/// forest accent highlighting the selected month (defaults to peak month).
/// Tapping any month column moves the highlight and readout immediately.
class MonthlyBarChart extends StatefulWidget {
  const MonthlyBarChart({
    super.key,
    required this.values,
    this.labels = const ['J', 'F', 'M', 'A', 'M', 'J', 'J', 'A', 'S', 'O', 'N', 'D'],
    this.fullLabels = const [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ],
    this.height = 192,
    this.showReadout = true,
    this.onMonthSelected,
  });

  final List<double> values;
  final List<String> labels;
  final List<String> fullLabels;
  final double height;
  final bool showReadout;
  final ValueChanged<int>? onMonthSelected;

  @override
  State<MonthlyBarChart> createState() => _MonthlyBarChartState();
}

class _MonthlyBarChartState extends State<MonthlyBarChart> {
  int? _selectedIdx;

  @override
  void didUpdateWidget(covariant MonthlyBarChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldMax =
        oldWidget.values.isEmpty ? 0.0 : oldWidget.values.reduce(math.max);
    final newMax =
        widget.values.isEmpty ? 0.0 : widget.values.reduce(math.max);
    if (_selectedIdx != null && _selectedIdx! >= widget.values.length) {
      _selectedIdx = null;
    } else if (oldMax <= 0 && newMax > 0) {
      _selectedIdx = null;
    }
  }

  String _fullLabelAt(int idx) {
    if (idx < widget.fullLabels.length) return widget.fullLabels[idx];
    return widget.labels[idx % widget.labels.length];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    final values = widget.values;
    final maxVal = values.isEmpty ? 0.0 : values.reduce(math.max);
    final peakIdx = maxVal > 0 ? values.indexOf(maxVal) : -1;
    final activeIdx = (_selectedIdx != null &&
            _selectedIdx! >= 0 &&
            _selectedIdx! < values.length)
        ? _selectedIdx!
        : peakIdx;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.showReadout && values.isNotEmpty) ...[
          Row(
            children: [
              if (activeIdx >= 0) ...[
                Text(
                  _fullLabelAt(activeIdx),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: c.ink,
                  ),
                ),
                const SizedBox(width: FolioSpace.s2),
                Text(
                  '${values[activeIdx].round()} pages eq.',
                  style: FolioTheme.figureStyle(
                    color: c.forest,
                    size: 13,
                    weight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                if (peakIdx >= 0 && activeIdx != peakIdx)
                  Text(
                    'Peak: ${_fullLabelAt(peakIdx)} (${values[peakIdx].round()})',
                    style: FolioTheme.figureStyle(
                      color: c.inkMuted,
                      size: 12,
                      weight: FontWeight.w400,
                    ),
                  )
                else if (peakIdx >= 0)
                  Text(
                    'Peak month',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: c.inkMuted,
                    ),
                  ),
              ] else
                Text(
                  'Tap a month to inspect',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: c.inkMuted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: FolioSpace.s3),
        ],
        SizedBox(
          height: widget.height,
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
                  final ratio = maxVal <= 0
                      ? 0.025
                      : (values[i] / maxVal).clamp(0.03, 1.0);
                  final isSelected = i == activeIdx;
                  final isPeak = i == peakIdx;
                  final barValue = values[i].round();
                  final monthName = _fullLabelAt(i);
                  return Expanded(
                    child: Semantics(
                      button: true,
                      selected: isSelected,
                      excludeSemantics: true,
                      label: '$monthName: $barValue pages eq.',
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          setState(() => _selectedIdx = i);
                          widget.onMonthSelected?.call(i);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              SizedBox(
                                height: 18,
                                child: isSelected
                                    ? Text(
                                        barValue.toString(),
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
                                    child: AnimatedContainer(
                                      duration: FolioMotion.duration(
                                        context,
                                        const Duration(milliseconds: 160),
                                      ),
                                      curve: FolioMotion.curve,
                                      decoration: BoxDecoration(
                                        color: maxVal <= 0
                                            ? c.surfaceMuted
                                            : (isSelected
                                                ? c.forest
                                                : (isPeak
                                                    ? c.forest.withValues(alpha: 0.28)
                                                    : c.ink.withValues(alpha: 0.14))),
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
                                  widget.labels[i % widget.labels.length],
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: isSelected
                                        ? FontWeight.w500
                                        : FontWeight.w400,
                                    color: isSelected ? c.ink : c.inkMuted,
                                    fontFeatures: FolioTheme.tabular,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
      ],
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
