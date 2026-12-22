import 'package:material_ui/material_ui.dart';

import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import '../widgets/folio_charts.dart';
import '../widgets/profile_avatar_button.dart';
import '../widgets/progress_ring.dart';
import 'wrapped_screen.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = FolioScope.of(context);
    final c = context.folio;

    final formats = store.formatBreakdown;
    final moods = store.moodBreakdown;
    final genres = store.genreBreakdown;
    final monthly = store.monthlyPages;
    final hasAnySessions = store.sessions.isNotEmpty;
    final year = DateTime.now().year;

    final formatSegments = [
      FormatSegment(
        label: 'Physical',
        value: formats[BookFormat.physical] ?? 0,
        color: c.forest,
      ),
      FormatSegment(
        label: 'E-book',
        value: formats[BookFormat.ebook] ?? 0,
        color: c.slate,
      ),
      FormatSegment(
        label: 'Audiobook',
        value: formats[BookFormat.audiobook] ?? 0,
        color: c.terracotta,
      ),
      FormatSegment(
        label: 'Comic / Manga',
        value: formats[BookFormat.comic] ?? 0,
        color: c.gold,
      ),
    ];

    final pagesText = store.totalPagesEquivalent >= 1000
        ? '${(store.totalPagesEquivalent / 1000).toStringAsFixed(1)}k'
        : '${store.totalPagesEquivalent}';

    return Scaffold(
      body: SafeArea(
        child: FolioPageFrame(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Stats', style: Theme.of(context).textTheme.displaySmall),
                        const SizedBox(height: 2),
                        Text(
                          hasAnySessions
                              ? '$year reading log'
                              : 'Updates as you log reading sessions',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontFeatures: FolioTheme.tabular,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const ProfileAvatarButton(),
                ],
              ),
              const SizedBox(height: 20),

              // Pure-number stat cards (label + figure + quiet comparison, no filler icons)
              Row(
                children: [
                  Expanded(
                    child: _KpiCard(
                      label: 'Books',
                      value: '${store.finishedCountThisYear}',
                      subtext: 'of ${store.annualGoal} goal',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _KpiCard(
                      label: 'Pages eq.',
                      value: pagesText,
                      subtext: '$year total',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _KpiCard(
                      label: 'Audio',
                      value: '${store.totalAudioHours}h',
                      subtext: 'listened',
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Dominant primary chart
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pages by month',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        hasAnySessions
                            ? 'Page-equivalents in $year · tap a month to inspect'
                            : 'No reading sessions logged yet',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 20),
                      MonthlyBarChart(values: monthly, height: 200),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Streak ledger
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Daily ledger',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const Spacer(),
                          Text(
                            '${store.streakDays}d streak',
                            style: FolioTheme.figureStyle(
                              color: store.streakDays > 0 ? c.forest : c.inkMuted,
                              size: 13.5,
                              weight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        hasAnySessions
                            ? 'Past 70 days'
                            : 'Log progress on any book to mark today',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 16),
                      StreakHeatmap(dailyMinutes: store.dailyMinutes),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // Compact stacked format breakdown (distinct chart type & smaller scale)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Formats',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const Spacer(),
                          Text(
                            '${store.libraryBooks.length} total',
                            style: FolioTheme.figureStyle(
                              color: c.inkMuted,
                              size: 13,
                              weight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      StackedFormatBar(segments: formatSegments),
                    ],
                  ),
                ),
              ),

              if (moods.isNotEmpty || genres.isNotEmpty) ...[
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (moods.isNotEmpty) ...[
                          Text('Top moods', style: Theme.of(context).textTheme.headlineSmall),
                          const SizedBox(height: 12),
                          _RankedBars(data: moods, color: c.forest),
                          if (genres.isNotEmpty) const SizedBox(height: 20),
                        ],
                        if (genres.isNotEmpty) ...[
                          Text('Top genres', style: Theme.of(context).textTheme.headlineSmall),
                          const SizedBox(height: 12),
                          _RankedBars(data: genres, color: c.inkSecondary),
                        ],
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 24),

              // Quiet editorial Wrapped entry card (replaces loud gradient banner)
              Card(
                child: InkWell(
                  borderRadius: BorderRadius.circular(FolioRadius.card),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const WrappedScreen()),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const BookmarkTick(width: 3, height: 36),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$year Awraqio Wrapped',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                store.finishedCountThisYear == 0 && !hasAnySessions
                                    ? 'Builds from your real reading logs'
                                    : 'View your year-in-review summary cards',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right_rounded, size: 20, color: c.inkMuted),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Goals section
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Goals', style: Theme.of(context).textTheme.headlineSmall),
                  TextButton(
                    onPressed: () => _showGoalEditor(context, store),
                    child: const Text('Edit goal'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ...store.challenges.map((ch) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          ProgressRing(
                            progress: ch.progress,
                            color: c.forest,
                            size: 48,
                            strokeWidth: 4,
                            child: Text(
                              '${ch.completed}',
                              style: FolioTheme.figureStyle(
                                color: c.ink,
                                size: 13,
                                weight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(ch.title, style: Theme.of(context).textTheme.titleMedium),
                                const SizedBox(height: 2),
                                Text(ch.subtitle, style: Theme.of(context).textTheme.bodyMedium),
                              ],
                            ),
                          ),
                          Text(
                            '${ch.completed}/${ch.target}',
                            style: FolioTheme.figureStyle(
                              color: c.inkSecondary,
                              size: 13.5,
                              weight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showGoalEditor(BuildContext context, FolioStore store) async {
    double target = store.annualGoal.toDouble();
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        final c = ctx.folio;
        return StatefulBuilder(
          builder: (ctx, setModal) => Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Annual reading goal', style: Theme.of(ctx).textTheme.headlineSmall),
                const SizedBox(height: 16),
                Text(
                  '${target.round()} books',
                  style: FolioTheme.figureStyle(
                    color: c.ink,
                    size: 32,
                    weight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Slider(
                  value: target.clamp(1, 150),
                  min: 1,
                  max: 150,
                  divisions: 149,
                  onChanged: (v) => setModal(() => target = v),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      store.setAnnualGoal(target.round());
                      Navigator.pop(ctx);
                    },
                    child: const Text('Save'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.subtext,
  });

  final String label;
  final String value;
  final String subtext;

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: Theme.of(context).textTheme.labelSmall),
            const SizedBox(height: 8),
            Text(
              value,
              style: FolioTheme.figureStyle(
                color: c.ink,
                size: 24,
                weight: FontWeight.w500,
                height: 1.1,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtext,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: FolioTheme.figureStyle(
                color: c.inkMuted,
                size: 12,
                weight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RankedBars extends StatelessWidget {
  const _RankedBars({required this.data, required this.color});

  final Map<String, int> data;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    if (data.isEmpty) return const SizedBox.shrink();
    final maxVal = data.values.reduce((a, b) => a > b ? a : b);

    return Column(
      children: data.entries.map((entry) {
        final ratio = maxVal == 0 ? 0.0 : entry.value / maxVal;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              SizedBox(
                width: 112,
                child: Text(
                  entry.key,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w400,
                    color: c.ink,
                  ),
                ),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 6,
                    backgroundColor: c.surfaceMuted,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 28,
                child: Text(
                  '${entry.value}',
                  textAlign: TextAlign.right,
                  style: FolioTheme.figureStyle(
                    color: c.inkSecondary,
                    size: 13,
                    weight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
