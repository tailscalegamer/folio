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

  /// Tries ISBN lookup first when query is an ISBN, then routes by mode:
  /// - Books: Open Library + Google Books, smartly merged & ranked by relevance
  /// - LN & Manga: AniList GraphQL (English/Romaji/Native) + Google Books fallback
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
        message = 'ISBN match from ${isbnMatch.sourceProvider ?? store.metadataProviderName}';
      } else {
        final fallback = await store.searchOnline(
          trimmed,
          languageCode: lang.isEmpty ? null : lang,
          mode: _mode,
        );
        results.addAll(fallback);
        message = fallback.isEmpty
            ? 'No ISBN or title match found. Try manual entry below.'
            : '${fallback.length} ranked results';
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
            ? 'No matches on AniList for "$trimmed". Try Books mode or Manual Entry.'
            : (lang == 'bn' && !store.hasGoogleBooksApiKey
                ? 'No Bangla matches found. Add a free Google Books API key in Profile → APIs & Data for stronger Bangla search, or add manually.'
                : 'No match for "$trimmed". Try adding it manually below.');
      } else {
        message = '${found.length} best matches (sorted by relevance & covers)';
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
                            _mode == SearchMode.lightNovelsAndManga
                                ? 'AniList · English, Romaji & Native titles'
                                : 'Google Books + Open Library · ISBN → Title → Manual',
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

            // Mode switcher: Books vs Light Novels & Manga
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 10),
                child: SegmentedButton<SearchMode>(
                  segments: const [
                    ButtonSegment(
                      value: SearchMode.books,
                      icon: Icon(Icons.menu_book_rounded, size: 17),
                      label: Text('Books & Bangla'),
                    ),
                    ButtonSegment(
                      value: SearchMode.lightNovelsAndManga,
                      icon: Icon(Icons.auto_stories_rounded, size: 17),
                      label: Text('LN & Manga'),
                    ),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (sel) {
                    setState(() {
                      _mode = sel.first;
                    });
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
                              ? 'Title in English, Romaji, or Japanese...'
                              : 'ISBN, title, author, or বাংলা বই...',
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

            // Language filter chips (useful for Bangla, Hindi, Japanese, Arabic, etc.)
            if (_mode == SearchMode.books)
              SliverToBoxAdapter(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 6),
                  child: Row(
                    children: SeedData.supportedLanguages.map((lang) {
                      final active = activeLang == lang.code;
                      return Padding(
                        padding: const EdgeInsets.only(right: 7),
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
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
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
                      const CircularProgressIndicator(),
                      const SizedBox(height: 12),
                      Text(
                        _mode == SearchMode.lightNovelsAndManga
                            ? 'Searching AniList...'
                            : 'Searching Google Books & Open Library...',
                      ),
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
                        child: Icon(
                          _mode == SearchMode.lightNovelsAndManga
                              ? Icons.auto_stories_outlined
                              : Icons.explore_outlined,
                          size: 32,
                          color: c.forest,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _statusMessage == null
                            ? (_mode == SearchMode.lightNovelsAndManga
                                ? 'Search Light Novels & Manga'
                                : 'Search books in any language')
                            : 'No matching edition found',
                        style: Theme.of(context).textTheme.headlineSmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _statusMessage ??
                            (_mode == SearchMode.lightNovelsAndManga
                                ? 'Powered by AniList (no API key needed) — returns English display titles alongside Romaji and Japanese/Korean/Chinese originals.'
                                : 'Try ISBN first for exact editions, or pick a language like বাংলা above. Add a free Google Books API key in Profile → APIs & Data for stronger non-English search.'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        alignment: WrapAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                            label: const Text('Scan ISBN'),
                            onPressed: () =>
                                showAddBookOrScanSheet(context, initialTab: 0),
                          ),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(backgroundColor: c.forest),
                            icon: const Icon(Icons.edit_note_rounded, size: 18),
                            label: Text(
                              _searchCtrl.text.trim().isNotEmpty && _activeTopic == null
                                  ? 'Add "${_searchCtrl.text.trim()}" Manually'
                                  : 'Add Manually',
                            ),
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
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_statusMessage != null)
                        Text(
                          _statusMessage!,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      if (_mode == SearchMode.books) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 7,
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
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Icon(Icons.help_outline_rounded, size: 20, color: c.inkMuted),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Not seeing the right edition or format?',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: c.ink,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _openManualFallback,
                            icon: const Icon(Icons.edit_note_rounded, size: 17),
                            label: const Text('Add Manually'),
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
                    if (altSubtitle.isNotEmpty)
                      Text(
                        altSubtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: c.inkMuted),
                      ),
                    Text(
                      book.author,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (book.communityRating > 0) ...[
                          StarRatingDisplay(rating: book.communityRating, size: 13),
                          Text(
                            book.communityRating.toStringAsFixed(1),
                            style: TextStyle(fontSize: 11.5, color: c.inkMuted),
                          ),
                        ],
                        if (book.sourceProvider != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: c.surfaceMuted,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              book.sourceProvider!,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: c.forest,
                              ),
                            ),
                          ),
                        if (book.language.isNotEmpty)
                          Text(
                            book.language.toUpperCase(),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: c.inkMuted,
                            ),
                          ),
                      ],
                    ),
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
                      tooltip: 'Choose format & add to library',
                      icon: const Icon(Icons.bookmark_add_outlined, size: 19),
                      onPressed: () => showAddToLibrarySheet(context, book),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
