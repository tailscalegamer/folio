import 'package:material_ui/material_ui.dart';

import '../data/seed_data.dart';
import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import '../widgets/barcode_scanner_sheet.dart';
import '../widgets/book_cover.dart';
import '../widgets/star_rating.dart';
import 'book_detail_screen.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final _searchCtrl = TextEditingController();
  final Set<String> _selectedMoods = {};
  final Set<String> _selectedTropes = {};
  ReadingPace? _selectedPace;
  BookFormat? _selectedFormat;
  bool _showFilters = false;

  bool _searchingOnline = false;
  List<Book> _onlineResults = const [];
  String? _onlineMessage;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _runOnlineSearch() async {
    final query = _searchCtrl.text.trim();
    if (query.isEmpty) return;
    final store = FolioScope.of(context);
    setState(() {
      _searchingOnline = true;
      _onlineMessage = null;
    });
    final results = await store.searchOnline(query);
    if (!mounted) return;
    setState(() {
      _searchingOnline = false;
      _onlineResults = results;
      _onlineMessage = results.isEmpty
          ? 'Offline or no matches found on ${store.metadataProviderName}. Showing local catalog.'
          : '${results.length} live results from ${store.metadataProviderName}';
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = FolioScope.of(context);
    final c = context.folio;
    final query = _searchCtrl.text.trim().toLowerCase();

    final pool = <Book>[
      ...store.allBooks,
      for (final r in _onlineResults)
        if (store.allBooks.every((b) => b.id != r.id)) r,
    ];

    final filtered = pool.where((b) {
      // Exclude any books matching user's hidden content warnings
      if (b.contentWarnings.any(store.excludedWarnings.contains)) {
        return false;
      }
      if (query.isNotEmpty) {
        final hay =
            '${b.title} ${b.author} ${b.genres.join(' ')} ${b.moods.join(' ')} ${b.tropes.join(' ')} ${b.isbn}'
                .toLowerCase();
        if (!hay.contains(query)) return false;
      }
      if (_selectedMoods.isNotEmpty &&
          !_selectedMoods.any(b.moods.contains)) {
        return false;
      }
      if (_selectedTropes.isNotEmpty &&
          !_selectedTropes.any(b.tropes.contains)) {
        return false;
      }
      if (_selectedPace != null && b.pace != _selectedPace) return false;
      if (_selectedFormat != null && b.format != _selectedFormat) return false;
      return true;
    }).toList();

    final recommendations = store.discoverBooks
        .where((b) => !b.contentWarnings.any(store.excludedWarnings.contains))
        .toList();

    final activeFilterCount = _selectedMoods.length +
        _selectedTropes.length +
        store.excludedWarnings.length +
        (_selectedPace != null ? 1 : 0) +
        (_selectedFormat != null ? 1 : 0);

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 16, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Discover', style: Theme.of(context).textTheme.displaySmall),
                          Text(
                            'Powered by ${store.metadataProviderName} · offline ready',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Scan barcode / ISBN',
                      icon: const Icon(Icons.qr_code_scanner_rounded),
                      onPressed: () => showAddBookOrScanSheet(context, initialTab: 0),
                    ),
                  ],
                ),
              ),
            ),

            // Search bar + online trigger
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _runOnlineSearch(),
                        decoration: InputDecoration(
                          hintText: 'Title, author, mood, trope, or ISBN...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded, size: 18),
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() {
                                      _onlineResults = const [];
                                      _onlineMessage = null;
                                    });
                                  },
                                )
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Filter moods, tropes & content warnings',
                      style: IconButton.styleFrom(
                        backgroundColor: activeFilterCount > 0
                            ? c.forest.withValues(alpha: 0.16)
                            : c.surfaceMuted,
                        padding: const EdgeInsets.all(13),
                      ),
                      onPressed: () => setState(() => _showFilters = !_showFilters),
                      icon: Badge(
                        isLabelVisible: activeFilterCount > 0,
                        label: Text('$activeFilterCount'),
                        backgroundColor: c.terracotta,
                        child: Icon(
                          Icons.tune_rounded,
                          color: activeFilterCount > 0 ? c.forest : c.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (query.isNotEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: _searchingOnline ? null : _runOnlineSearch,
                        icon: _searchingOnline
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.cloud_download_outlined, size: 16),
                        label: Text(
                          _searchingOnline
                              ? 'Searching ${store.metadataProviderName}...'
                              : 'Search ${store.metadataProviderName}',
                        ),
                      ),
                      if (_onlineMessage != null) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _onlineMessage!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: c.inkMuted),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

            // Quick mood pills
            SliverToBoxAdapter(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                child: Row(
                  children: SeedData.allMoods.take(7).map((mood) {
                    final selected = _selectedMoods.contains(mood);
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: FilterChip(
                        label: Text(mood),
                        selected: selected,
                        onSelected: (_) => setState(() {
                          selected
                              ? _selectedMoods.remove(mood)
                              : _selectedMoods.add(mood);
                        }),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

            // Expandable rich filter drawer (Pace, Format, Tropes, Content Warnings)
            if (_showFilters)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Smart Filters', style: Theme.of(context).textTheme.titleMedium),
                              TextButton(
                                onPressed: () {
                                  setState(() {
                                    _selectedMoods.clear();
                                    _selectedTropes.clear();
                                    _selectedPace = null;
                                    _selectedFormat = null;
                                  });
                                },
                                child: const Text('Reset'),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text('Pace', style: Theme.of(context).textTheme.labelSmall),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 7,
                            children: ReadingPace.values.map((p) {
                              return ChoiceChip(
                                label: Text(p.label),
                                selected: _selectedPace == p,
                                onSelected: (_) => setState(
                                  () => _selectedPace = _selectedPace == p ? null : p,
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 12),
                          Text('Format', style: Theme.of(context).textTheme.labelSmall),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 7,
                            children: BookFormat.values.map((f) {
                              return ChoiceChip(
                                label: Text(f.shortLabel),
                                selected: _selectedFormat == f,
                                onSelected: (_) => setState(
                                  () => _selectedFormat = _selectedFormat == f ? null : f,
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 12),
                          Text('Tropes', style: Theme.of(context).textTheme.labelSmall),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 7,
                            runSpacing: 6,
                            children: SeedData.allTropes.take(6).map((t) {
                              final sel = _selectedTropes.contains(t);
                              return FilterChip(
                                label: Text(t),
                                selected: sel,
                                onSelected: (_) => setState(
                                  () => sel
                                      ? _selectedTropes.remove(t)
                                      : _selectedTropes.add(t),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Icon(Icons.shield_outlined, size: 15, color: c.terracotta),
                              const SizedBox(width: 6),
                              Text(
                                'EXCLUDE CONTENT WARNINGS',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: c.terracotta),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 7,
                            runSpacing: 6,
                            children: SeedData.allContentWarnings.map((w) {
                              final excluded = store.excludedWarnings.contains(w);
                              return FilterChip(
                                label: Text(w),
                                selected: excluded,
                                selectedColor: c.terracotta.withValues(alpha: 0.18),
                                onSelected: (_) => store.toggleExcludedWarning(w),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // "Because You Read…" horizontal recommendations when browsing
            if (query.isEmpty && recommendations.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                  child: Text(
                    'Recommended For You',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 236,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    scrollDirection: Axis.horizontal,
                    itemCount: recommendations.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 14),
                    itemBuilder: (context, i) {
                      final book = recommendations[i];
                      return _RecommendationCard(book: book);
                    },
                  ),
                ),
              ),
            ],

            // Filtered catalog list
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
                child: Text(
                  query.isEmpty && activeFilterCount == 0
                      ? 'Browse Catalog (${filtered.length})'
                      : 'Results (${filtered.length})',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
            ),
            if (filtered.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Center(
                    child: Text(
                      'No books match your filters. Try adjusting moods or content warnings.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 40),
                sliver: SliverList.separated(
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) => _DiscoverRow(book: filtered[i]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RecommendationCard extends StatelessWidget {
  const _RecommendationCard({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    return SizedBox(
      width: 142,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => BookDetailScreen(bookId: book.id)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            BookCover(book: book, width: 142, height: 170),
            const SizedBox(height: 8),
            Text(
              book.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              book.recommendedBecause ?? book.author,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: c.forest, height: 1.25),
            ),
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

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => BookDetailScreen(bookId: book.id)),
        ),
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      '${book.author} · ${book.format.shortLabel}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        StarRatingDisplay(rating: book.communityRating, size: 13),
                        const SizedBox(width: 5),
                        Text(
                          book.communityRating.toStringAsFixed(1),
                          style: TextStyle(fontSize: 11.5, color: c.inkMuted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 5,
                      children: [
                        ...book.moods.take(2).map(
                              (m) => Text(
                                m,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: c.forest,
                                ),
                              ),
                            ),
                        if (book.contentWarnings.isNotEmpty)
                          Text(
                            '· ${book.contentWarnings.length} CW',
                            style: TextStyle(
                              fontSize: 11,
                              color: c.terracotta,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              book.inLibrary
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
                        book.shelf.shortLabel,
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
