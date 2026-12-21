import 'package:material_ui/material_ui.dart';

import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import '../widgets/barcode_scanner_sheet.dart';
import '../widgets/book_cover.dart';
import '../widgets/progress_ring.dart';
import '../widgets/star_rating.dart';
import '../widgets/update_progress_sheet.dart';
import 'book_detail_screen.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key});

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  ShelfStatus? _selectedShelf;
  BookFormat? _selectedFormat;

  @override
  Widget build(BuildContext context) {
    final store = FolioScope.of(context);
    final c = context.folio;

    final currentlyReading = store.libraryBooks
        .where((b) => b.shelf == ShelfStatus.reading)
        .toList();

    final filtered = store.libraryBooks.where((b) {
      if (_selectedShelf != null && b.shelf != _selectedShelf) return false;
      if (_selectedFormat != null && b.format != _selectedFormat) return false;
      return true;
    }).toList();

    final goalProgress = store.annualGoal == 0
        ? 0.0
        : (store.finishedCountThisYear / store.annualGoal).clamp(0.0, 1.0);

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            // Editorial header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 16, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Folio',
                            style: Theme.of(context).textTheme.displaySmall,
                          ),
                          Text(
                            '${store.libraryBooks.length} books across 4 formats',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                    // Streak pill
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: c.terracotta.withValues(alpha: 0.13),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.local_fire_department_rounded,
                            size: 16,
                            color: c.terracotta,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${store.streakDays}d',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                              color: c.terracotta,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: 'Scan ISBN',
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      onPressed: () => showAddBookOrScanSheet(context, initialTab: 0),
                    ),
                    IconButton(
                      tooltip: store.darkMode ? 'Paper theme' : 'Midnight theme',
                      icon: Icon(
                        store.darkMode
                            ? Icons.light_mode_outlined
                            : Icons.dark_mode_outlined,
                      ),
                      onPressed: store.toggleDarkMode,
                    ),
                  ],
                ),
              ),
            ),

            // Annual Reading Goal mini-banner
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 18),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        ProgressRing(
                          progress: goalProgress,
                          color: c.forest,
                          size: 62,
                          strokeWidth: 7,
                          child: Text(
                            '${(goalProgress * 100).round()}%',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: c.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '2026 Reading Goal',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${store.finishedCountThisYear} of ${store.annualGoal} books finished · ahead of pace',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            backgroundColor: c.surfaceMuted,
                            foregroundColor: c.ink,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                          ),
                          onPressed: () => showAddBookOrScanSheet(context, initialTab: 1),
                          child: const Text('+ Add'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Currently Reading Carousel
            if (currentlyReading.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Currently Reading',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      Text(
                        '${currentlyReading.length} active',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 184,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    scrollDirection: Axis.horizontal,
                    itemCount: currentlyReading.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 14),
                    itemBuilder: (context, index) {
                      final book = currentlyReading[index];
                      return _CurrentlyReadingCard(book: book);
                    },
                  ),
                ),
              ),
            ],

            // Shelves & Format Filters
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                child: Text(
                  'Your Shelves',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('All (${store.libraryBooks.length})'),
                        selected: _selectedShelf == null,
                        onSelected: (_) => setState(() => _selectedShelf = null),
                      ),
                    ),
                    ...ShelfStatus.values.map((s) {
                      final count = store.libraryBooks
                          .where((b) => b.shelf == s)
                          .length;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text('${s.shortLabel} ($count)'),
                          selected: _selectedShelf == s,
                          onSelected: (_) => setState(
                            () => _selectedShelf = _selectedShelf == s ? null : s,
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: Row(
                  children: BookFormat.values.map((f) {
                    final active = _selectedFormat == f;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        avatar: Icon(f.icon, size: 15, color: active ? c.forest : c.inkMuted),
                        label: Text(f.shortLabel),
                        selected: active,
                        onSelected: (_) => setState(
                          () => _selectedFormat = active ? null : f,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

            // Shelf Book List
            if (filtered.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      'No books match these filters yet.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
                sliver: SliverList.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) => _LibraryBookTile(book: filtered[i]),
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'library_add_fab',
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add / Scan'),
        onPressed: () => showAddBookOrScanSheet(context),
      ),
    );
  }
}

class _CurrentlyReadingCard extends StatelessWidget {
  const _CurrentlyReadingCard({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    return SizedBox(
      width: 288,
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => BookDetailScreen(bookId: book.id),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                BookCover(book: book, width: 92, height: 140),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: c.surfaceMuted,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(book.format.icon, size: 11, color: c.forest),
                            const SizedBox(width: 4),
                            Text(
                              book.format.shortLabel,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: c.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        book.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        book.author,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const Spacer(),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: book.progress,
                          minHeight: 6,
                          backgroundColor: c.surfaceMuted,
                          color: c.forest,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${book.progressPercent}%',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: c.forest,
                              ),
                            ),
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(999),
                            onTap: () => showUpdateProgressSheet(context, book),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: c.forest,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Log',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Theme.of(context).colorScheme.onPrimary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LibraryBookTile extends StatelessWidget {
  const _LibraryBookTile({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => BookDetailScreen(bookId: book.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              BookCover(book: book, width: 62, height: 92, showFormatBadge: false),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(book.format.icon, size: 13, color: c.forest),
                        const SizedBox(width: 4),
                        Text(
                          '${book.format.shortLabel} · ${book.shelf.shortLabel}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: c.inkMuted,
                          ),
                        ),
                        const Spacer(),
                        if (book.userRating != null)
                          StarRatingDisplay(rating: book.userRating!, size: 13),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      book.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      book.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 8),
                    if (book.shelf == ShelfStatus.reading ||
                        book.shelf == ShelfStatus.dnf)
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(999),
                              child: LinearProgressIndicator(
                                value: book.progress,
                                minHeight: 5,
                                backgroundColor: c.surfaceMuted,
                                color: book.shelf == ShelfStatus.dnf
                                    ? c.inkMuted
                                    : c.forest,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${book.progressPercent}%',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: c.inkMuted,
                            ),
                          ),
                        ],
                      )
                    else
                      Wrap(
                        spacing: 6,
                        children: book.moods.take(2).map((m) {
                          return Text(
                            '#$m',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: c.forest,
                            ),
                          );
                        }).toList(),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
