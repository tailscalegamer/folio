import 'package:material_ui/material_ui.dart';

import '../data/seed_data.dart';
import '../models/book.dart';
import '../services/book_api_service.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import '../widgets/barcode_scanner_sheet.dart';
import '../widgets/book_cover.dart';
import '../widgets/book_options_sheet.dart';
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
  SearchMode _mode = SearchMode.books;
  String? _languageOverride;
  String _sourceFilter = 'All';
  bool _loading = false;
  List<Book> _results = const [];
  String? _statusMessage;
  String? _activeTopic;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool _looksLikeIsbn(String input) {
    final cleaned = input.replaceAll(RegExp(r'[^0-9Xx]'), '');
    return RegExp(r'^\d{9}[\dXx]$|^\d{13}$').hasMatch(cleaned);
  }

  String _effectiveLanguage(FolioStore store) =>
      _languageOverride ?? store.preferredLanguage;

  Future<void> _search(String query, {String? topicLabel}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    final store = FolioScope.of(context);
    final lang = _effectiveLanguage(store);
    setState(() {
      _loading = true;
      _activeTopic = topicLabel;
      _sourceFilter = 'All';
      _statusMessage = null;
    });

    final results = <Book>[];
    String? message;

    if (_looksLikeIsbn(trimmed)) {
      final isbnMatch = await store.lookupByIsbnOnline(trimmed);
      if (isbnMatch != null) {
        results.add(isbnMatch);
        message = 'ISBN match · ${isbnMatch.sourceProvider ?? store.metadataProviderName}';
      } else {
        final fallback = await store.searchOnline(
          trimmed,
          languageCode: lang.isEmpty ? null : lang,
          mode: _mode,
        );
        results.addAll(fallback);
        message = fallback.isEmpty
            ? 'No ISBN or title match found'
            : '${fallback.length} results';
      }
    } else {
      final found = await store.searchOnline(
        trimmed,
        languageCode: lang.isEmpty ? null : lang,
        mode: _mode,
      );
      results.addAll(found);
      if (found.isEmpty) {
        message = _mode == SearchMode.lightNovelsAndManga
            ? 'No matches on AniList for "$trimmed"'
            : (lang == 'bn' && !store.hasGoogleBooksApiKey
                ? 'No Bangla matches found. Add a Google Books key in Profile for broader coverage.'
                : 'No match for "$trimmed"');
      } else {
        message = '${found.length} matches sorted by relevance and covers';
      }
    }

    if (!mounted) return;
    setState(() {
      _loading = false;
      _results = results;
      _statusMessage = message;
    });
  }

  void _openManualFallback() {
    final raw = _searchCtrl.text.trim();
    final isIsbn = _looksLikeIsbn(raw);
    showAddBookOrScanSheet(
      context,
      initialTab: 1,
      initialIsbn: isIsbn ? raw.replaceAll(RegExp(r'[^0-9Xx]'), '') : null,
      initialTitle: !isIsbn && _activeTopic == null ? raw : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = FolioScope.of(context);
    final c = context.folio;
    final activeLang = _effectiveLanguage(store);

    final visible = _results.where((b) {
      if (b.contentWarnings.any(store.excludedWarnings.contains)) return false;
      if (_sourceFilter != 'All') {
        final src = b.sourceProvider ?? '';
        if (!src.contains(_sourceFilter)) return false;
      }
      return true;
    }).toList();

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
                            Text('Discover', style: Theme.of(context).textTheme.displaySmall),
                            const SizedBox(height: 2),
                            Text(
                              _mode == SearchMode.lightNovelsAndManga
                                  ? 'AniList · English, Romaji, and native titles'
                                  : 'Open Library and Google Books',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ],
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

              // Mode switcher
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: SegmentedButton<SearchMode>(
                    segments: const [
                      ButtonSegment(
                        value: SearchMode.books,
                        icon: Icon(Icons.menu_book_rounded, size: 16),
                        label: Text('Books & Bangla'),
                      ),
                      ButtonSegment(
                        value: SearchMode.lightNovelsAndManga,
                        icon: Icon(Icons.auto_stories_rounded, size: 16),
                        label: Text('LN & Manga'),
                      ),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (sel) {
                      setState(() => _mode = sel.first);
                      if (_searchCtrl.text.trim().isNotEmpty) {
                        _search(_searchCtrl.text);
                      }
                    },
                  ),
                ),
              ),

              // Search bar
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (v) => _search(v),
                          decoration: InputDecoration(
                            hintText: _mode == SearchMode.lightNovelsAndManga
                                ? 'Search light novels or manga'
                                : 'Search ISBN, title, or author',
                            prefixIcon: const Icon(Icons.search_rounded, size: 20),
                            suffixIcon: _searchCtrl.text.isNotEmpty
                                ? IconButton(
                                    tooltip: 'Clear search',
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
                        onPressed: _loading ? null : () => _search(_searchCtrl.text),
                        child: const Text('Search'),
                      ),
                    ],
                  ),
                ),
              ),

              // Language filter chips
              if (_mode == SearchMode.books)
                SliverToBoxAdapter(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                    child: Row(
                      children: SeedData.supportedLanguages.map((lang) {
                        final active = activeLang == lang.code;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            label: Text(lang.label),
                            selected: active,
                            onSelected: (_) {
                              setState(() => _languageOverride = lang.code);
                              if (_searchCtrl.text.trim().isNotEmpty) {
                                _search(_searchCtrl.text);
                              }
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),

              // Topic chips
              SliverToBoxAdapter(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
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
                            _search(
                              _mode == SearchMode.lightNovelsAndManga
                                  ? topic
                                  : 'subject:$topic',
                              topicLabel: topic,
                            );
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),

              if (_loading)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2, color: c.forest),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _mode == SearchMode.lightNovelsAndManga
                              ? 'Searching AniList'
                              : 'Searching catalogs',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                )
              else if (_results.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 48),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          _mode == SearchMode.lightNovelsAndManga
                              ? Icons.auto_stories_outlined
                              : Icons.search_rounded,
                          size: 28,
                          color: c.inkMuted,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _statusMessage == null
                              ? (_mode == SearchMode.lightNovelsAndManga
                                  ? 'Search light novels and manga'
                                  : 'Search books across languages')
                              : 'No matching edition found',
                          style: Theme.of(context).textTheme.headlineSmall,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _statusMessage ??
                              (_mode == SearchMode.lightNovelsAndManga
                                  ? 'Powered by AniList with English, Romaji, and native script titles.'
                                  : 'Search by ISBN first for exact editions, or by title and author. Add a Google Books key in Profile for broader Bangla coverage.'),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 24),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          alignment: WrapAlignment.center,
                          children: [
                            OutlinedButton.icon(
                              icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                              label: const Text('Scan ISBN'),
                              onPressed: () =>
                                  showAddBookOrScanSheet(context, initialTab: 0),
                            ),
                            FilledButton.icon(
                              icon: const Icon(Icons.edit_note_rounded, size: 18),
                              label: const Text('Add manually'),
                              onPressed: _openManualFallback,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_statusMessage != null)
                          Text(
                            _statusMessage!,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontFeatures: FolioTheme.tabular,
                                ),
                          ),
                        if (_mode == SearchMode.books) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: ['All', 'Open Library', 'Google Books']
                                .map((src) {
                              return ChoiceChip(
                                label: Text(src),
                                selected: _sourceFilter == src,
                                onSelected: (_) =>
                                    setState(() => _sourceFilter = src),
                              );
                            }).toList(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  sliver: SliverList.separated(
                    itemCount: visible.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, i) => _DiscoverRow(book: visible[i]),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
                    child: Card(
                      color: c.surfaceMuted,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Not the right edition or format',
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                            ),
                            TextButton(
                              onPressed: _openManualFallback,
                              child: const Text('Add manually'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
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
    final altSubtitle = [
      if (book.alternateTitles.isNotEmpty) book.alternateTitles.first,
      if (book.originalTitle != null &&
          book.originalTitle!.isNotEmpty &&
          book.originalTitle != book.title)
        book.originalTitle!,
    ].join(' · ');

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(FolioRadius.card),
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
              BookCover(book: book, width: 60, height: 90, showFormatBadge: false),
              const SizedBox(width: 16),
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
                    if (altSubtitle.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          altSubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                    const SizedBox(height: 2),
                    Text(
                      book.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (book.communityRating > 0) ...[
                          StarRatingDisplay(rating: book.communityRating, size: 13),
                          Text(
                            book.communityRating.toStringAsFixed(1),
                            style: FolioTheme.figureStyle(
                              color: c.inkSecondary,
                              size: 12,
                              weight: FontWeight.w500,
                            ),
                          ),
                        ],
                        if (book.sourceProvider != null)
                          Text(
                            book.sourceProvider!,
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: c.forest,
                                ),
                          ),
                        if (book.language.isNotEmpty)
                          Text(
                            book.language.toUpperCase(),
                            style: Theme.of(context).textTheme.labelSmall,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              saved
                  ? Text(
                      'Saved',
                      style: Theme.of(context).textTheme.labelSmall,
                    )
                  : IconButton.outlined(
                      tooltip: 'Add to library',
                      style: IconButton.styleFrom(
                        side: BorderSide(color: c.divider),
                        foregroundColor: c.forest,
                      ),
                      icon: const Icon(Icons.bookmark_add_outlined, size: 20),
                      onPressed: () => showAddToLibrarySheet(context, book),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
