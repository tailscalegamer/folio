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
            tooltip: 'Add Quote or Note',
            icon: const Icon(Icons.format_quote_rounded),
            onPressed: () => _showAddQuoteDialog(context, book),
          ),
          IconButton(
            tooltip: 'Write Review',
            icon: const Icon(Icons.rate_review_outlined),
            onPressed: () => _showAddReviewSheet(context, book),
          ),
          if (inLibrary)
            IconButton(
              tooltip: 'Remove from library',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () {
                store.removeFromLibrary(book.id);
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Removed "${book.title}" from library.')),
                );
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          // Hero header
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: inLibrary ? () => showEditBookSheet(context, book) : null,
                child: Stack(
                  children: [
                    BookCover(book: book, width: 122, height: 182),
                    if (inLibrary)
                      Positioned(
                        left: 6,
                        bottom: 6,
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: const Icon(
                            Icons.photo_camera_outlined,
                            size: 13,
                            color: Color(0xFFFFF8EC),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: c.surfaceMuted,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(book.format.icon, size: 13, color: c.forest),
                          const SizedBox(width: 5),
                          Text(
                            '${book.format.label} · ${book.lengthSummary}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: c.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      book.title,
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${book.author} · ${book.publicationYear}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    if (book.communityRating > 0) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          StarRatingDisplay(rating: book.communityRating, size: 16),
                          const SizedBox(width: 6),
                          Text(
                            book.communityRating.toStringAsFixed(1),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: c.ink,
                              fontSize: 13,
                            ),
                          ),
                          if (book.ratingsCount > 0)
                            Text(
                              ' (${book.ratingsCount})',
                              style: TextStyle(color: c.inkMuted, fontSize: 12),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _MiniTag(label: book.pace.label, color: c.slate),
                        if (book.genres.isNotEmpty)
                          _MiniTag(label: book.genres.first, color: c.plum),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Shelf & Progress Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Shelf Status', style: Theme.of(context).textTheme.labelLarge),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: ShelfStatus.values.map((s) {
                      final active = inLibrary && book.shelf == s;
                      return ChoiceChip(
                        avatar: Icon(s.icon, size: 15),
                        label: Text(s.shortLabel),
                        selected: active,
                        onSelected: (_) {
                          if (!inLibrary) {
                            showAddToLibrarySheet(context, book);
                          } else {
                            store.moveShelf(book.id, s);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Moved "${book.title}" to ${s.label}.'),
                              ),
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
                      Text(
                        book.progressSummary,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        '${book.progressPercent}%',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: c.forest,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: book.progress,
                      minHeight: 8,
                      backgroundColor: c.surfaceMuted,
                      color: c.forest,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: c.forest,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          icon: Icon(
                            inLibrary
                                ? Icons.trending_up_rounded
                                : Icons.bookmark_add_outlined,
                            size: 18,
                          ),
                          label: Text(
                            inLibrary ? 'Update Progress' : 'Add & Pick Format',
                          ),
                          onPressed: () => inLibrary
                              ? showUpdateProgressSheet(context, book)
                              : showAddToLibrarySheet(context, book),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          side: BorderSide(color: c.divider),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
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

          const SizedBox(height: 22),
          Text('Synopsis', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(book.synopsis, style: Theme.of(context).textTheme.bodyLarge),

          const SizedBox(height: 18),
          Text('Moods & Tropes', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              ...book.moods.map(
                (m) => _MiniTag(label: m, color: c.forest, filled: true),
              ),
              ...book.tropes.map(
                (t) => _MiniTag(label: t, color: c.terracotta),
              ),
            ],
          ),

          // Expandable Content Warnings
          const SizedBox(height: 18),
          Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => setState(() => _warningsExpanded = !_warningsExpanded),
              child: Padding(
                padding: const EdgeInsets.all(14),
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
                              ? c.forest
                              : c.terracotta,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            book.contentWarnings.isEmpty
                                ? 'No major content warnings reported'
                                : 'Content Warnings (${book.contentWarnings.length})',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        if (book.contentWarnings.isNotEmpty)
                          Icon(
                            _warningsExpanded
                                ? Icons.expand_less_rounded
                                : Icons.expand_more_rounded,
                            color: c.inkMuted,
                          ),
                      ],
                    ),
                    if (_warningsExpanded && book.contentWarnings.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: book.contentWarnings
                            .map((w) => _MiniTag(label: w, color: c.terracotta))
                            .toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // Quotes & Notes
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Quotes & Notes (${quotes.length})',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              TextButton.icon(
                onPressed: () => _showAddQuoteDialog(context, book),
                icon: const Icon(Icons.add, size: 17),
                label: const Text('Add'),
              ),
            ],
          ),
          if (quotes.isEmpty)
            Text(
              'Save your favorite passages or private thoughts from this book.',
              style: Theme.of(context).textTheme.bodyMedium,
            )
          else
            ...quotes.map(
              (q) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '“${q.text}”',
                          style: FolioTheme.editorialSerif.copyWith(
                            fontSize: 15,
                            fontStyle: FontStyle.italic,
                            color: c.ink,
                            height: 1.4,
                          ),
                        ),
                        if (q.personalNote.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(q.personalNote, style: Theme.of(context).textTheme.bodyMedium),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Text(
                              q.locationLabel,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: c.inkMuted,
                              ),
                            ),
                            if (q.isPrivate) ...[
                              const SizedBox(width: 8),
                              Icon(Icons.lock_outline_rounded, size: 13, color: c.inkMuted),
                            ],
                            const Spacer(),
                            TextButton.icon(
                              onPressed: () => showQuoteCardSheet(
                                context,
                                quote: q,
                                book: book,
                              ),
                              icon: const Icon(Icons.ios_share_rounded, size: 15),
                              label: const Text('Card'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // Ratings & Reviews
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Your Rating & Reviews',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              TextButton.icon(
                onPressed: () => _showAddReviewSheet(context, book),
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Write'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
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
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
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
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: c.terracotta.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'SPOILER',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: c.terracotta,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (hidden)
                        InkWell(
                          onTap: () => store.toggleSpoilerReveal(r.id),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: c.surfaceMuted,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'This review contains spoilers — tap to reveal',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: c.inkMuted,
                                fontWeight: FontWeight.w600,
                                fontSize: 12.5,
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
          const SizedBox(height: 10),
          Text(
            'ISBN-13: ${book.isbn}',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 11.5),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddQuoteDialog(BuildContext context, Book book) async {
    final textCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    bool isPrivate = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final c = ctx.folio;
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
                  Text('Save Quote or Note', style: Theme.of(ctx).textTheme.headlineSmall),
                  const SizedBox(height: 12),
                  TextField(
                    controller: textCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Passage / Highlight',
                      hintText: 'Paste or type a favorite line...',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: locCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Location (page, chapter, or timestamp)',
                      hintText: 'e.g., p. 142',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Personal reflection (optional)',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: isPrivate,
                    activeThumbColor: c.forest,
                    title: const Text('Keep private in my journal'),
                    onChanged: (v) => setModalState(() => isPrivate = v),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: c.forest),
                      onPressed: () {
                        if (textCtrl.text.trim().isEmpty) return;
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
                      child: const Text('Save Highlight'),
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

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final c = ctx.folio;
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
                  Text('Write Review', style: Theme.of(ctx).textTheme.headlineSmall),
                  const SizedBox(height: 12),
                  HalfStarRatingPicker(
                    rating: rating,
                    onChanged: (r) => setModalState(() => rating = r),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: bodyCtrl,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Your thoughts',
                      hintText: 'Share how it felt to read...',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: hasSpoilers,
                    activeThumbColor: c.terracotta,
                    title: const Text('Contains spoilers'),
                    onChanged: (v) => setModalState(() => hasSpoilers = v),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: c.forest),
                      onPressed: () {
                        if (bodyCtrl.text.trim().isEmpty) return;
                        FolioScope.of(context).addReview(
                          bookId: book.id,
                          rating: rating,
                          body: bodyCtrl.text,
                          moodTags: book.moods.take(2).toList(),
                          containsSpoilers: hasSpoilers,
                        );
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Review posted to your feed!')),
                        );
                      },
                      child: const Text('Post Review'),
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

class _MiniTag extends StatelessWidget {
  const _MiniTag({
    required this.label,
    required this.color,
    this.filled = false,
  });

  final String label;
  final Color color;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: filled ? color.withValues(alpha: 0.14) : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: filled ? 0.25 : 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
