import 'package:material_ui/material_ui.dart';

import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import '../widgets/book_cover.dart';
import '../widgets/book_options_sheet.dart';
import '../widgets/quote_card_sheet.dart';
import '../widgets/star_rating.dart';
import '../widgets/update_progress_sheet.dart';

class BookDetailScreen extends StatefulWidget {
  const BookDetailScreen({super.key, required this.bookId});

  final String bookId;

  @override
  State<BookDetailScreen> createState() => _BookDetailScreenState();
}

class _BookDetailScreenState extends State<BookDetailScreen> {
  bool _warningsExpanded = false;

  @override
  Widget build(BuildContext context) {
    final store = FolioScope.of(context);
    final book = store.bookById(widget.bookId);
    final c = context.folio;

    if (book == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Book not found')),
      );
    }

    final quotes = store.quotesForBook(book.id);
    final reviews = store.reviewsForBook(book.id);
    final inLibrary = store.libraryBooks.any((b) => b.id == book.id);

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (inLibrary)
            IconButton(
              tooltip: 'Edit book details',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => showEditBookSheet(context, book),
            ),
          IconButton(
            tooltip: 'Add quote or note',
            icon: const Icon(Icons.format_quote_rounded),
            onPressed: () => _showAddQuoteDialog(context, book),
          ),
          IconButton(
            tooltip: 'Write review',
            icon: const Icon(Icons.rate_review_outlined),
            onPressed: () => _showAddReviewSheet(context, book),
          ),
          if (inLibrary)
            IconButton(
              tooltip: 'Remove from library',
              icon: Icon(Icons.delete_outline_rounded, color: c.inkSecondary),
              onPressed: () {
                store.removeFromLibrary(book.id);
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Removed "${book.title}"')),
                );
              },
            ),
        ],
      ),
      body: FolioPageFrame(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
          children: [
            // Hero header
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(FolioRadius.sm),
                  onTap: inLibrary ? () => showEditBookSheet(context, book) : null,
                  child: Stack(
                    children: [
                      BookCover(book: book, width: 120, height: 180),
                      if (inLibrary)
                        Positioned(
                          left: 6,
                          bottom: 6,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: const Color(0xCC1A1917),
                              borderRadius: BorderRadius.circular(FolioRadius.xs),
                            ),
                            child: const Icon(
                              Icons.photo_camera_outlined,
                              size: 12,
                              color: Color(0xFFF6F5F1),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${book.format.label} · ${book.lengthSummary}',
                        style: FolioTheme.figureStyle(
                          color: c.inkMuted,
                          size: 12,
                          weight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        book.title,
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      if (book.originalTitle != null &&
                          book.originalTitle!.isNotEmpty &&
                          book.originalTitle != book.title) ...[
                        const SizedBox(height: 4),
                        Text(
                          book.originalTitle!,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                      const SizedBox(height: 4),
                      Text(
                        '${book.author} · ${book.publicationYear}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontFeatures: FolioTheme.tabular,
                            ),
                      ),
                      if (book.communityRating > 0) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            StarRatingDisplay(rating: book.communityRating, size: 15),
                            const SizedBox(width: 8),
                            Text(
                              book.communityRating.toStringAsFixed(1),
                              style: FolioTheme.figureStyle(
                                color: c.ink,
                                size: 13,
                                weight: FontWeight.w500,
                              ),
                            ),
                            if (book.ratingsCount > 0)
                              Text(
                                ' (${book.ratingsCount})',
                                style: FolioTheme.figureStyle(
                                  color: c.inkMuted,
                                  size: 12,
                                  weight: FontWeight.w400,
                                ),
                              ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),
                      Text(
                        [
                          book.pace.label,
                          if (book.genres.isNotEmpty) book.genres.first,
                          if (book.sourceProvider != null) book.sourceProvider!,
                        ].join(' · '),
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Shelf & progress card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Shelf status', style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: ShelfStatus.values.map((s) {
                        final active = inLibrary && book.shelf == s;
                        return ChoiceChip(
                          avatar: Icon(s.icon, size: 16, color: active ? c.forest : c.inkMuted),
                          label: Text(s.shortLabel),
                          selected: active,
                          onSelected: (_) {
                            if (!inLibrary) {
                              showAddToLibrarySheet(context, book);
                            } else {
                              store.moveShelf(book.id, s);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Moved to ${s.label}')),
                              );
                            }
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            book.progressSummary,
                            style: FolioTheme.figureStyle(
                              color: c.inkSecondary,
                              size: 13,
                              weight: FontWeight.w400,
                            ),
                          ),
                        ),
                        Text(
                          '${book.progressPercent}%',
                          style: FolioTheme.figureStyle(
                            color: c.forest,
                            size: 13,
                            weight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: LinearProgressIndicator(
                        value: book.progress,
                        minHeight: 6,
                        backgroundColor: c.surfaceMuted,
                        color: c.forest,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            icon: Icon(
                              inLibrary
                                  ? Icons.trending_up_rounded
                                  : Icons.bookmark_add_outlined,
                              size: 18,
                            ),
                            label: Text(inLibrary ? 'Update progress' : 'Add to library'),
                            onPressed: () => inLibrary
                                ? showUpdateProgressSheet(context, book)
                                : showAddToLibrarySheet(context, book),
                          ),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton.icon(
                          icon: Icon(
                            inLibrary ? Icons.edit_outlined : Icons.format_quote_rounded,
                            size: 18,
                          ),
                          label: Text(inLibrary ? 'Edit' : 'Quote'),
                          onPressed: () => inLibrary
                              ? showEditBookSheet(context, book)
                              : _showAddQuoteDialog(context, book),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            if (store.readestStatsForBook(book.id) case final stats?) ...[
              const SizedBox(height: FolioSpace.s4),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(FolioSpace.cardPad),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const BookmarkTick(height: 16),
                          const SizedBox(width: FolioSpace.s2),
                          Text(
                            'Readest reading stats',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ],
                      ),
                      const SizedBox(height: FolioSpace.s3),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  stats.totalMinutes >= 60
                                      ? '${stats.totalMinutes ~/ 60}h ${stats.totalMinutes % 60}m'
                                      : '${stats.totalMinutes}m',
                                  style: FolioTheme.figureStyle(
                                    color: c.ink,
                                    size: 16,
                                  ),
                                ),
                                Text(
                                  'Time read',
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${stats.totalPages}',
                                  style: FolioTheme.figureStyle(
                                    color: c.ink,
                                    size: 16,
                                  ),
                                ),
                                Text(
                                  'Pages logged',
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${stats.sessionsCount}',
                                  style: FolioTheme.figureStyle(
                                    color: c.ink,
                                    size: 16,
                                  ),
                                ),
                                Text(
                                  'Sessions',
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],

            const SizedBox(height: 24),
            Text('Synopsis', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(book.synopsis, style: Theme.of(context).textTheme.bodyLarge),

            if (book.moods.isNotEmpty || book.tropes.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text('Moods and tropes', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ...book.moods.map((m) => _QuietTag(label: m)),
                  ...book.tropes.map((t) => _QuietTag(label: t)),
                ],
              ),
            ],

            // Expandable content warnings
            const SizedBox(height: 20),
            Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(FolioRadius.card),
                onTap: () => setState(() => _warningsExpanded = !_warningsExpanded),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            book.contentWarnings.isEmpty
                                ? Icons.verified_outlined
                                : Icons.warning_amber_rounded,
                            size: 18,
                            color: book.contentWarnings.isEmpty
                                ? c.inkMuted
                                : c.terracotta,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              book.contentWarnings.isEmpty
                                  ? 'No content warnings listed'
                                  : 'Content warnings (${book.contentWarnings.length})',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          if (book.contentWarnings.isNotEmpty)
                            Icon(
                              _warningsExpanded
                                  ? Icons.expand_less_rounded
                                  : Icons.expand_more_rounded,
                              color: c.inkMuted,
                              size: 20,
                            ),
                        ],
                      ),
                      if (_warningsExpanded && book.contentWarnings.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: book.contentWarnings
                              .map((w) => _QuietTag(label: w, warning: true))
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),

            // Quotes & notes
            const SizedBox(height: 24),
            Row(
              children: [
                Text(
                  'Quotes and notes',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(width: 8),
                Text(
                  '${quotes.length}',
                  style: FolioTheme.figureStyle(
                    color: c.inkMuted,
                    size: 13.5,
                    weight: FontWeight.w400,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => _showAddQuoteDialog(context, book),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Add'),
                ),
              ],
            ),
            if (quotes.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Save passages or private thoughts from this book',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              )
            else
              ...quotes.map(
                (q) => Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          BookmarkTick(color: Color(book.coverPrimaryHex), height: 40),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '“${q.text}”',
                                  style: FolioTheme.editorialSerif.copyWith(
                                    fontSize: 15,
                                    color: c.ink,
                                    height: 1.45,
                                  ),
                                ),
                                if (q.personalNote.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    q.personalNote,
                                    style: Theme.of(context).textTheme.bodyMedium,
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Text(
                                      q.locationLabel,
                                      style: FolioTheme.figureStyle(
                                        color: c.inkMuted,
                                        size: 12,
                                        weight: FontWeight.w400,
                                      ),
                                    ),
                                    if (q.isPrivate) ...[
                                      const SizedBox(width: 8),
                                      Icon(
                                        Icons.lock_outline_rounded,
                                        size: 14,
                                        color: c.inkMuted,
                                      ),
                                    ],
                                    const Spacer(),
                                    TextButton.icon(
                                      onPressed: () => showQuoteCardSheet(
                                        context,
                                        quote: q,
                                        book: book,
                                      ),
                                      icon: const Icon(Icons.ios_share_rounded, size: 16),
                                      label: const Text('Card'),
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
              ),

            // Rating & reviews
            const SizedBox(height: 24),
            Row(
              children: [
                Text(
                  'Your rating and reviews',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const Spacer(),
                TextButton.icon(
                  onPressed: () => _showAddReviewSheet(context, book),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Write'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: HalfStarRatingPicker(
                  rating: book.userRating ?? 0,
                  onChanged: (r) => store.setBookRating(book.id, r),
                ),
              ),
            ),
            const SizedBox(height: 12),
            ...reviews.map((r) {
              final hidden = r.containsSpoilers && !store.isSpoilerRevealed(r.id);
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              r.reviewerName,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(width: 8),
                            StarRatingDisplay(rating: r.rating, size: 14),
                            const Spacer(),
                            if (r.containsSpoilers)
                              Text(
                                'Spoiler',
                                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                      color: c.terracotta,
                                    ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        if (hidden)
                          InkWell(
                            borderRadius: BorderRadius.circular(FolioRadius.control),
                            onTap: () => store.toggleSpoilerReveal(r.id),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: c.surfaceMuted,
                                borderRadius: BorderRadius.circular(FolioRadius.control),
                              ),
                              child: Text(
                                'Spoiler hidden — tap to reveal',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: c.inkSecondary,
                                  fontWeight: FontWeight.w500,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          )
                        else
                          Text(r.body, style: Theme.of(context).textTheme.bodyLarge),
                      ],
                    ),
                  ),
                ),
              );
            }),
            if (book.isbn.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'ISBN ${book.isbn}',
                style: FolioTheme.figureStyle(
                  color: c.inkMuted,
                  size: 12,
                  weight: FontWeight.w400,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _showAddQuoteDialog(BuildContext context, Book book) async {
    final textCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    bool isPrivate = false;
    String? error;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) => Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              4,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Save quote or note', style: Theme.of(ctx).textTheme.headlineSmall),
                  const SizedBox(height: 16),
                  TextField(
                    controller: textCtrl,
                    maxLines: 3,
                    onChanged: (_) {
                      if (error != null) setModalState(() => error = null);
                    },
                    decoration: InputDecoration(
                      labelText: 'Passage',
                      hintText: 'Type or paste a line',
                      errorText: error,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: locCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Location',
                      hintText: 'p. 142',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Reflection (optional)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: isPrivate,
                    title: const Text('Keep private'),
                    onChanged: (v) => setModalState(() => isPrivate = v),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        if (textCtrl.text.trim().isEmpty) {
                          setModalState(() => error = 'Enter a passage or note');
                          return;
                        }
                        FolioScope.of(context).addQuote(
                          bookId: book.id,
                          text: textCtrl.text,
                          locationLabel: locCtrl.text,
                          personalNote: noteCtrl.text,
                          tags: const ['Favorite'],
                          isPrivate: isPrivate,
                        );
                        Navigator.pop(ctx);
                      },
                      child: const Text('Save'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    textCtrl.dispose();
    locCtrl.dispose();
    noteCtrl.dispose();
  }

  Future<void> _showAddReviewSheet(BuildContext context, Book book) async {
    double rating = book.userRating ?? 4.0;
    final bodyCtrl = TextEditingController();
    bool hasSpoilers = false;
    String? error;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) => Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              4,
              20,
              MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Write review', style: Theme.of(ctx).textTheme.headlineSmall),
                  const SizedBox(height: 16),
                  HalfStarRatingPicker(
                    rating: rating,
                    onChanged: (r) => setModalState(() => rating = r),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: bodyCtrl,
                    maxLines: 4,
                    onChanged: (_) {
                      if (error != null) setModalState(() => error = null);
                    },
                    decoration: InputDecoration(
                      labelText: 'Thoughts',
                      hintText: 'Write your notes on this book',
                      errorText: error,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: hasSpoilers,
                    title: const Text('Contains spoilers'),
                    onChanged: (v) => setModalState(() => hasSpoilers = v),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () {
                        if (bodyCtrl.text.trim().isEmpty) {
                          setModalState(() => error = 'Enter your review text');
                          return;
                        }
                        FolioScope.of(context).addReview(
                          bookId: book.id,
                          rating: rating,
                          body: bodyCtrl.text,
                          moodTags: book.moods.take(2).toList(),
                          containsSpoilers: hasSpoilers,
                        );
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Review saved locally')),
                        );
                      },
                      child: const Text('Save review'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    bodyCtrl.dispose();
  }
}

class _QuietTag extends StatelessWidget {
  const _QuietTag({required this.label, this.warning = false});

  final String label;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: warning
            ? c.terracotta.withValues(alpha: 0.1)
            : c.surfaceMuted,
        borderRadius: BorderRadius.circular(FolioRadius.control),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: warning ? c.terracotta : c.inkSecondary,
        ),
      ),
    );
  }
}
