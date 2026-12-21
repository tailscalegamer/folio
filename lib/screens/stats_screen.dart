import 'package:material_ui/material_ui.dart';

import '../data/seed_data.dart';
import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import '../widgets/folio_charts.dart';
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

    final donutSegments = [
      DonutSegment(
        label: 'Physical',
        value: (formats[BookFormat.physical] ?? 0).toDouble(),
        color: c.forest,
      ),
      DonutSegment(
        label: 'E-book',
        value: (formats[BookFormat.ebook] ?? 0).toDouble(),
        color: c.slate,
      ),
      DonutSegment(
        label: 'Audiobook',
        value: (formats[BookFormat.audiobook] ?? 0).toDouble(),
        color: c.terracotta,
      ),
      DonutSegment(
        label: 'Comic / Manga',
        value: (formats[BookFormat.comic] ?? 0).toDouble(),
        color: c.gold,
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
          children: [
            Text('Reading Stats', style: Theme.of(context).textTheme.displaySmall),
            Text(
              '2026 insights across print, e-books, audio & manga',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),

            // Year-in-Review ("Wrapped") Hero Banner
            InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const WrappedScreen()),
              ),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [c.forest, const Color(0xFF1E392E)],
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'YEAR IN REVIEW',
                            style: TextStyle(
                              color: c.gold,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.6,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Your 2026 Folio Wrapped',
                            style: FolioTheme.editorialSerif.copyWith(
                              color: const Color(0xFFFFF8EC),
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Tap to flip through your top moods, longest book & reader persona.',
                            style: TextStyle(
                              color: const Color(0xFFFFF8EC).withValues(alpha: 0.78),
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: Color(0xFFFFF8EC),
                        size: 24,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // KPI grid
            Row(
              children: [
                Expanded(
                  child: _KpiTile(
                    label: 'Books Read',
                    value: '${store.finishedCountThisYear}',
                    icon: Icons.menu_book_rounded,
                    color: c.forest,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _KpiTile(
                    label: 'Pages Eq.',
                    value: '${(store.totalPagesEquivalent / 1000).toStringAsFixed(1)}k',
                    icon: Icons.layers_rounded,
                    color: c.terracotta,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _KpiTile(
                    label: 'Audio Hrs',
                    value: '${store.totalAudioHours}h',
                    icon: Icons.headphones_rounded,
                    color: c.gold,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Reading Streak & Heatmap
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.local_fire_department_rounded, color: c.terracotta, size: 20),
                        const SizedBox(width: 6),
                        Text(
                          '${store.streakDays}-Day Reading Streak',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Last 10 weeks of daily reading activity',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 14),
                    StreakHeatmap(dailyMinutes: store.dailyMinutes),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Monthly Pages Chart
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Pages Read by Month', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(
                      'Includes audio & chapter page-equivalents',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 14),
                    const MonthlyBarChart(values: SeedData.monthlyPages),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Format Breakdown Donut
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Format Breakdown', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 14),
                    DonutBreakdownChart(
                      segments: donutSegments,
                      centerTitle: '${store.libraryBooks.length}',
                      centerSubtitle: 'books',
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Mood & Genre distributions
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Top Moods', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 10),
                    _HorizontalBars(data: moods, color: c.forest),
                    const SizedBox(height: 18),
                    Text('Top Genres', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 10),
                    _HorizontalBars(data: genres, color: c.terracotta),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Challenges & Goal editor
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Challenges & Goals', style: Theme.of(context).textTheme.headlineSmall),
                TextButton.icon(
                  onPressed: () => _showGoalEditor(context, store),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Edit Goal'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...store.challenges.map((ch) {
              final accent = Color(ch.accentHex);
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        ProgressRing(
                          progress: ch.progress,
                          color: accent,
                          size: 52,
                          strokeWidth: 6,
                          child: Text(
                            '${ch.completed}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: c.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(ch.title, style: Theme.of(context).textTheme.titleMedium),
                              Text(ch.subtitle, style: Theme.of(context).textTheme.bodyMedium),
                            ],
                          ),
                        ),
                        Text(
                          '${ch.completed}/${ch.target}',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: accent,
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
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Adjust 2026 Goal', style: Theme.of(ctx).textTheme.headlineSmall),
                const SizedBox(height: 12),
                Center(
                  child: Text(
                    '${target.round()} books',
                    style: FolioTheme.editorialSerif.copyWith(
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                      color: c.forest,
                    ),
                  ),
                ),
                Slider(
                  value: target.clamp(5, 120),
                  min: 5,
                  max: 120,
                  divisions: 115,
                  activeColor: c.forest,
                  onChanged: (v) => setModal(() => target = v),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: c.forest),
                    onPressed: () {
                      store.setAnnualGoal(target.round());
                      Navigator.pop(ctx);
                    },
                    child: const Text('Save Goal'),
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

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 8),
            Text(
              value,
              style: FolioTheme.editorialSerif.copyWith(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: c.ink,
              ),
            ),
            Text(
              label,
              style: TextStyle(fontSize: 11.5, color: c.inkMuted, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _HorizontalBars extends StatelessWidget {
  const _HorizontalBars({required this.data, required this.color});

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
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(
            children: [
              SizedBox(
                width: 108,
                child: Text(
                  entry.key,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.ink),
                ),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 8,
                    backgroundColor: c.surfaceMuted,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 24,
                child: Text(
                  '${entry.value}',
                  textAlign: TextAlign.right,
                  style: TextStyle(fontSize: 12, color: c.inkMuted, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
