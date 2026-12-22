import 'package:material_ui/material_ui.dart';

import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import '../widgets/awraqio_logo.dart';
import '../widgets/barcode_scanner_sheet.dart';
import '../widgets/book_cover.dart';
import '../widgets/profile_avatar_button.dart';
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
        child: FolioPageFrame(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AwraqioLogo(
                                  size: 26,
                                  backgroundColor: AwraqioBrand.iconBg,
                                  borderRadius: FolioRadius.sm,
                                ),
                                const SizedBox(width: FolioSpace.s2),
                                Flexible(
                                  child: Text(
                                    'Awraqio',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .displaySmall,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              store.libraryBooks.isEmpty
                                  ? 'Personal library'
                                  : '${store.libraryBooks.length} ${store.libraryBooks.length == 1 ? 'book' : 'books'} saved locally',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontFeatures: FolioTheme.tabular,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      if (store.streakDays > 0)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: Text(
                            '${store.streakDays}d streak',
                            style: FolioTheme.figureStyle(
                              color: c.forest,
                              size: 13,
                              weight: FontWeight.w500,
                            ),
                          ),
                        ),
                      IconButton(
                        tooltip: 'Scan ISBN',
                        icon: const Icon(Icons.qr_code_scanner_rounded),
                        onPressed: () =>
                            showAddBookOrScanSheet(context, initialTab: 0),
                      ),
                      const ProfileAvatarButton(),
                    ],
                  ),
                ),
              ),

              // Annual reading goal card
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          ProgressRing(
                            progress: goalProgress,
                            color: c.forest,
                            size: 56,
                            strokeWidth: 5,
                            child: Text(
                              '${(goalProgress * 100).round()}%',
                              style: FolioTheme.figureStyle(
                                color: c.ink,
                                size: 12.5,
                                weight: FontWeight.w500,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${DateTime.now().year} reading goal',
                                  style: Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  store.finishedCountThisYear == 0
                                      ? '0 of ${store.annualGoal} books finished'
                                      : '${store.finishedCountThisYear} of ${store.annualGoal} books finished',
                                  style: FolioTheme.figureStyle(
                                    color: c.inkMuted,
                                    size: 13.5,
                                    weight: FontWeight.w400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Empty library state
              if (store.libraryBooks.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 96),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.menu_book_outlined,
                          size: 28,
                          color: c.inkMuted,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Your bookshelf is empty',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Scan an ISBN barcode, search Open Library, AniList, or Google Books, or add a book manually.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 24),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          alignment: WrapAlignment.center,
                          children: [
                            FilledButton.icon(
                              icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                              label: const Text('Scan barcode'),
                              onPressed: () =>
                                  showAddBookOrScanSheet(context, initialTab: 0),
                            ),
                            OutlinedButton.icon(
                              icon: const Icon(Icons.edit_note_rounded, size: 18),
                              label: const Text('Add manually'),
                              onPressed: () =>
                                  showAddBookOrScanSheet(context, initialTab: 1),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                if (currentlyReading.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                      child: Row(
                        children: [
                          const BookmarkTick(width: 3, height: 18),
                          const SizedBox(width: 8),
                          Text(
                            'Currently reading',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const Spacer(),
                          Text(
                            '${currentlyReading.length}',
                            style: FolioTheme.figureStyle(
                              color: c.inkMuted,
                              size: 13,
                              weight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 176,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        scrollDirection: Axis.horizontal,
                        itemCount: currentlyReading.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (context, index) =>
                            _CurrentlyReadingCard(book: currentlyReading[index]),
                      ),
                    ),
                  ),
                ],
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
                    child: Text(
                      'Shelves',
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
                            label: Text(
                              'All  ${store.libraryBooks.length}',
                              style: const TextStyle(fontFeatures: FolioTheme.tabular),
                            ),
                            selected: _selectedShelf == null,
                            onSelected: (_) => setState(() => _selectedShelf = null),
                          ),
                        ),
                        ...ShelfStatus.values.map((s) {
                          final count =
                              store.libraryBooks.where((b) => b.shelf == s).length;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(
                                '${s.shortLabel}  $count',
                                style: const TextStyle(fontFeatures: FolioTheme.tabular),
                              ),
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
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: Row(
                      children: BookFormat.values.map((f) {
                        final active = _selectedFormat == f;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            avatar: Icon(
                              f.icon,
                              size: 16,
                              color: active ? c.forest : c.inkMuted,
                            ),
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
                if (filtered.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Center(
                        child: Text(
                          'No books on this shelf',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                    sliver: SliverList.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, i) => _LibraryBookTile(book: filtered[i]),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'library_add_fab',
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text('Add book'),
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
          borderRadius: BorderRadius.circular(FolioRadius.card),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => BookDetailScreen(bookId: book.id),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                BookCover(book: book, width: 92, height: 140),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        book.format.shortLabel,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      const SizedBox(height: 4),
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
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: book.progress,
                          minHeight: 4,
                          backgroundColor: c.surfaceMuted,
                          color: c.forest,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${book.progressPercent}%',
                              style: FolioTheme.figureStyle(
                                color: c.inkSecondary,
                                size: 12.5,
                                weight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Semantics(
                            button: true,
                            label: 'Log progress for ${book.title}',
                            child: InkWell(
                              borderRadius: BorderRadius.circular(FolioRadius.control),
                              onTap: () => showUpdateProgressSheet(context, book),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: 44,
                                  minHeight: 36,
                                ),
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    'Log',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w500,
                                      color: c.forest,
                                    ),
                                  ),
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
        borderRadius: BorderRadius.circular(FolioRadius.card),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => BookDetailScreen(bookId: book.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              BookCover(book: book, width: 60, height: 90, showFormatBadge: false),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '${book.format.shortLabel} · ${book.shelf.shortLabel}',
                          style: Theme.of(context).textTheme.labelSmall,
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
                    const SizedBox(height: 2),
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
                              borderRadius: BorderRadius.circular(2),
                              child: LinearProgressIndicator(
                                value: book.progress,
                                minHeight: 4,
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
                            style: FolioTheme.figureStyle(
                              color: c.inkMuted,
                              size: 12,
                              weight: FontWeight.w500,
                            ),
                          ),
                        ],
                      )
                    else
                      Text(
                        book.lengthSummary,
                        style: FolioTheme.figureStyle(
                          color: c.inkMuted,
                          size: 12.5,
                          weight: FontWeight.w400,
                        ),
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
