import 'package:material_ui/material_ui.dart';

import '../data/seed_data.dart';
import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import '../widgets/barcode_scanner_sheet.dart';
import '../widgets/book_cover.dart';
import '../widgets/profile_avatar_button.dart';
import '../widgets/star_rating.dart';
import 'book_detail_screen.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final _searchCtrl = TextEditingController();
  bool _loading = false;
  List<Book> _results = const [];
  String? _statusMessage;
  String? _activeTopic;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _search(String query, {String? topicLabel}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final store = FolioScope.of(context);
    setState(() {
      _loading = true;
      _activeTopic = topicLabel;
      _statusMessage = null;
    });
    final found = await store.searchOnline(trimmed);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _results = found;
      _statusMessage = found.isEmpty
          ? 'No results from ${store.metadataProviderName} (check internet connection or try Manual Entry).'
          : '${found.length} books from ${store.metadataProviderName}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = FolioScope.of(context);
    final c = context.folio;

    final visible = _results
        .where((b) => !b.contentWarnings.any(store.excludedWarnings.contains))
        .toList();

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Discover', style: Theme.of(context).textTheme.displaySmall),
                          Text(
                            'Live search · ${store.metadataProviderName} + covers',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Scan ISBN barcode',
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      onPressed: () => showAddBookOrScanSheet(context, initialTab: 0),
                    ),
                    const ProfileAvatarButton(),
                  ],
                ),
              ),
            ),

            // Search bar
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onSubmitted: (v) => _search(v),
                        decoration: InputDecoration(
                          hintText: 'Search title, author, or ISBN...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded, size: 18),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() {
                                      _results = const [];
                                      _activeTopic = null;
                                      _statusMessage = null;
                                    });
                                  },
                                )
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: c.forest,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _loading ? null : () => _search(_searchCtrl.text),
                      child: const Text('Go'),
                    ),
                  ],
                ),
              ),
            ),

            // Topic chips that query Open Library directly
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
                child: Row(
                  children: SeedData.discoverTopics.map((topic) {
                    final active = _activeTopic == topic;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(topic),
                        selected: active,
                        onSelected: (_) {
                          _searchCtrl.text = topic;
                          _search('subject:$topic', topicLabel: topic);
                        },
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

            if (_loading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(),
                      SizedBox(height: 12),
                      Text('Searching Open Library...'),
                    ],
                  ),
                ),
              )
            else if (_results.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(28, 12, 28, 48),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 70,
                        height: 70,
                        decoration: BoxDecoration(
                          color: c.surfaceMuted,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.explore_outlined, size: 32, color: c.forest),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _statusMessage == null
                            ? 'Search real books & covers'
                            : 'No matches found',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _statusMessage ??
                            'Type a title, author, or ISBN above—or tap a topic chip—to fetch live results and cover thumbnails from Open Library.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 18),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.edit_note_rounded, size: 18),
                        label: const Text('Add Book Manually'),
                        onPressed: () =>
                            showAddBookOrScanSheet(context, initialTab: 1),
                      ),
                    ],
                  ),
                ),
              )
            else ...[
              if (_statusMessage != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                    child: Text(
                      _statusMessage!,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                sliver: SliverList.separated(
                  itemCount: visible.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) => _DiscoverRow(book: visible[i]),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DiscoverRow extends StatelessWidget {
  const _DiscoverRow({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context) {
    final store = FolioScope.of(context);
    final c = context.folio;
    final saved = store.libraryBooks.any((b) => b.id == book.id);

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          store.upsertExternalBook(book, notify: false);
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => BookDetailScreen(bookId: book.id)),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              BookCover(book: book, width: 64, height: 96, showFormatBadge: false),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      book.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      book.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        if (book.communityRating > 0) ...[
                          StarRatingDisplay(rating: book.communityRating, size: 13),
                          const SizedBox(width: 5),
                          Text(
                            book.communityRating.toStringAsFixed(1),
                            style: TextStyle(fontSize: 11.5, color: c.inkMuted),
                          ),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          '${book.publicationYear} · ${book.lengthSummary}',
                          style: TextStyle(fontSize: 11.5, color: c.inkMuted),
                        ),
                      ],
                    ),
                    if (book.genres.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        book.genres.take(2).join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: c.forest,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              saved
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: c.surfaceMuted,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Saved',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: c.inkMuted,
                        ),
                      ),
                    )
                  : IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: c.forest,
                        foregroundColor: Theme.of(context).colorScheme.onPrimary,
                      ),
                      tooltip: 'Add to Want to Read',
                      icon: const Icon(Icons.bookmark_add_outlined, size: 19),
                      onPressed: () {
                        store.upsertExternalBook(book, notify: false);
                        store.addToLibrary(book.id);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Added "${book.title}" to Want to Read.'),
                          ),
                        );
                      },
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
