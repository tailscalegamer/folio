import 'dart:math' as math;

import '../models/book.dart';
import 'anilist_service.dart';
import 'book_api_service.dart';
import 'google_books_service.dart';

/// Multi-provider router combining:
/// - **AniList** (no key) for Light Novels, Manga, Manhwa & Manhua
/// - **Open Library** (no key) for English, classics, ISBNs & rich covers
/// - **Google Books** (optional in-app key) for Bangla & multilingual coverage
///
/// Results from multiple providers are **smartly merged** (combining the best
/// cover, synopsis, page count, ISBN & ratings) and **ranked by relevance +
/// metadata quality** rather than blindly putting one provider first.
class CompositeBookService implements BookMetadataService {
  CompositeBookService({
    required GoogleBooksService googleBooks,
    AniListService? aniList,
    OpenLibraryService? openLibrary,
  })  : _googleBooks = googleBooks, // ignore: prefer_initializing_formals
        _aniList = aniList ?? AniListService(),
        _openLibrary = openLibrary ?? OpenLibraryService();

  final GoogleBooksService _googleBooks;
  final AniListService _aniList;
  final OpenLibraryService _openLibrary;

  @override
  String get providerName => _googleBooks.hasApiKey
      ? 'Open Library · Google Books · AniList'
      : 'Open Library · AniList (Google Books optional)';

  @override
  String get coversProviderName => _googleBooks.hasApiKey
      ? 'Open Library · Google Books · AniList Covers'
      : 'Open Library & AniList Covers';

  @override
  Future<List<Book>> searchBooks(
    String query, {
    int limit = 16,
    String? languageCode,
    SearchMode mode = SearchMode.books,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    if (mode == SearchMode.lightNovelsAndManga) {
      final aniResults = await _aniList.searchBooks(
        trimmed,
        limit: limit,
        languageCode: languageCode,
        mode: mode,
      );
      if (aniResults.length >= 6) {
        return mergeAndRank(
          aniResults,
          query: trimmed,
          preferredLanguage: languageCode,
        );
      }
      final gbResults = await _googleBooks.searchBooks(
        trimmed,
        limit: 6,
        languageCode: languageCode,
        mode: mode,
      );
      return mergeAndRank(
        [...aniResults, ...gbResults],
        query: trimmed,
        preferredLanguage: languageCode,
      );
    }

    // Query both Open Library and Google Books in parallel, then merge best
    // fields across duplicates and rank strictly by relevance & data quality.
    final futures = await Future.wait<List<Book>>([
      _openLibrary.searchBooks(
        trimmed,
        limit: limit,
        languageCode: languageCode,
        mode: mode,
      ),
      _googleBooks.searchBooks(
        trimmed,
        limit: limit,
        languageCode: languageCode,
        mode: mode,
      ),
    ]);

    return mergeAndRank(
      [...futures[0], ...futures[1]],
      query: trimmed,
      preferredLanguage: languageCode,
    );
  }

  @override
  Future<Book?> fetchByIsbn(String isbn) async {
    final futures = await Future.wait<Book?>([
      _openLibrary.fetchByIsbn(isbn),
      _googleBooks.fetchByIsbn(isbn),
    ]);
    final candidates = futures.whereType<Book>().toList();
    if (candidates.isEmpty) return null;
    if (candidates.length == 1) return candidates.first;
    return _mergeBooks(candidates[0], candidates[1]);
  }

  /// Merges duplicate editions across providers and sorts by relevance to
  /// [query] plus cover/metadata completeness.
  static List<Book> mergeAndRank(
    List<Book> input, {
    required String query,
    String? preferredLanguage,
  }) {
    final merged = <Book>[];
    final isbnIndex = <String, int>{};
    final keyIndex = <String, int>{};

    for (final book in input) {
      final cleanIsbn = _cleanIsbn(book.isbn);
      final titleAuthorKey = _titleAuthorKey(book);

      int? existingIdx;
      if (cleanIsbn.length >= 10 && isbnIndex.containsKey(cleanIsbn)) {
        existingIdx = isbnIndex[cleanIsbn];
      } else if (keyIndex.containsKey(titleAuthorKey)) {
        existingIdx = keyIndex[titleAuthorKey];
      }

      if (existingIdx != null) {
        final combined = _mergeBooks(merged[existingIdx], book);
        merged[existingIdx] = combined;
        final combinedIsbn = _cleanIsbn(combined.isbn);
        if (combinedIsbn.length >= 10) isbnIndex[combinedIsbn] = existingIdx;
        keyIndex[_titleAuthorKey(combined)] = existingIdx;
      } else {
        final idx = merged.length;
        merged.add(book);
        if (cleanIsbn.length >= 10) isbnIndex[cleanIsbn] = idx;
        keyIndex[titleAuthorKey] = idx;
      }
    }

    final scored = merged.asMap().entries.map((entry) {
      final score = scoreBook(
        entry.value,
        query: query,
        preferredLanguage: preferredLanguage,
      );
      return (book: entry.value, score: score, origIndex: entry.key);
    }).toList();

    scored.sort((a, b) {
      final cmp = b.score.compareTo(a.score);
      if (cmp != 0) return cmp;
      return a.origIndex.compareTo(b.origIndex);
    });

    return scored.map((e) => e.book).toList();
  }

  /// Scores how relevant and complete a [Book] result is for [query].
  static double scoreBook(
    Book book, {
    required String query,
    String? preferredLanguage,
  }) {
    final q = _normalizeText(query);
    if (q.isEmpty) return 0;

    final qBare = _stripLeadingArticle(q);
    final qTokens = _tokenize(qBare.isEmpty ? q : qBare);

    final titleNorm = _normalizeText(book.title);
    final titleBare = _stripLeadingArticle(titleNorm);
    final titleTokens = _tokenize(titleBare).toSet();

    final authorNorm = _normalizeText(book.author);
    final authorTokens = _tokenize(authorNorm).toSet();

    final altNorms = [
      if (book.originalTitle != null && book.originalTitle!.trim().isNotEmpty)
        _normalizeText(book.originalTitle!),
      ...book.alternateTitles.map(_normalizeText),
    ].where((t) => t.isNotEmpty).toList();

    double score = 0;

    // 1. Title relevance (strongest signal)
    bool matchedTitle = false;
    if (titleNorm == q || (qBare.isNotEmpty && titleBare == qBare)) {
      score += 120;
      matchedTitle = true;
    } else if (titleBare.startsWith(qBare) || titleNorm.startsWith(q)) {
      score += 78;
      matchedTitle = true;
    } else if (titleNorm.contains(q) || (qBare.isNotEmpty && titleBare.contains(qBare))) {
      score += 56;
      matchedTitle = true;
    }

    if (qTokens.isNotEmpty) {
      final titleHits = qTokens.where(titleTokens.contains).length;
      if (titleHits == qTokens.length) {
        score += 36;
        matchedTitle = true;
      } else if (titleHits > 0) {
        score += 26 * (titleHits / qTokens.length);
        matchedTitle = true;
      }
      // Slight preference against massively padded titles for short queries
      if (titleTokens.length > qTokens.length + 4 && titleBare != qBare) {
        score -= 6;
      }
    }

    // 2. Alternate / original title relevance (great for LN/Manga & Bangla)
    bool matchedAlt = false;
    for (final alt in altNorms) {
      final altBare = _stripLeadingArticle(alt);
      if (alt == q || (qBare.isNotEmpty && altBare == qBare)) {
        score += 85;
        matchedAlt = true;
        break;
      } else if (alt.contains(q) || (qBare.isNotEmpty && altBare.contains(qBare))) {
        score += 42;
        matchedAlt = true;
      }
    }

    // 3. Author relevance
    bool matchedAuthor = false;
    if (authorNorm.contains(q)) {
      score += 45;
      matchedAuthor = true;
    } else if (qTokens.isNotEmpty) {
      final authorHits = qTokens.where(authorTokens.contains).length;
      if (authorHits > 0) {
        score += 24 * (authorHits / qTokens.length);
        matchedAuthor = true;
      }
    }

    // Push completely unrelated results to the bottom
    if (!matchedTitle && !matchedAlt && !matchedAuthor) {
      score -= 45;
    }

    // 4. Language match bonus
    final prefLang = preferredLanguage?.trim().toLowerCase() ?? '';
    if (prefLang.isNotEmpty && book.language.toLowerCase() == prefLang) {
      score += 22;
    }

    // 5. Metadata quality & cover completeness
    final hasCover = book.coverUrl != null && book.coverUrl!.trim().isNotEmpty;
    if (hasCover) score += 26;

    if (_hasRealSynopsis(book.synopsis)) score += 10;
    if (book.totalUnits > 0 && book.totalUnits != 250) score += 5;
    if (_cleanIsbn(book.isbn).length >= 10) score += 6;

    // 6. Rating / popularity trust (logarithmic so giants don't drown exact matches)
    if (book.ratingsCount > 0) {
      score += math.min(12.0, math.log(book.ratingsCount + 1) * 1.4);
    }
    if (book.communityRating > 0) {
      score += book.communityRating * 1.1;
    }

    return score;
  }

  static Book _mergeBooks(Book a, Book b) {
    final aHasCover = a.coverUrl != null && a.coverUrl!.trim().isNotEmpty;
    final bHasCover = b.coverUrl != null && b.coverUrl!.trim().isNotEmpty;

    final aSynReal = _hasRealSynopsis(a.synopsis);
    final bSynReal = _hasRealSynopsis(b.synopsis);
    final bestSynopsis = (aSynReal && bSynReal)
        ? (b.synopsis.length > a.synopsis.length ? b.synopsis : a.synopsis)
        : (aSynReal ? a.synopsis : (bSynReal ? b.synopsis : a.synopsis));

    final aIsbn = _cleanIsbn(a.isbn);
    final bIsbn = _cleanIsbn(b.isbn);
    final bestIsbn = (bIsbn.length == 13 && aIsbn.length != 13)
        ? b.isbn
        : (aIsbn.isNotEmpty ? a.isbn : b.isbn);

    final aHasRealUnits = a.totalUnits > 0 && a.totalUnits != 250;
    final bHasRealUnits = b.totalUnits > 0 && b.totalUnits != 250;
    final bestUnits = aHasRealUnits
        ? a.totalUnits
        : (bHasRealUnits ? b.totalUnits : a.totalUnits);

    final useBRating = b.ratingsCount > a.ratingsCount ||
        (a.communityRating <= 0 && b.communityRating > 0);

    final providers = <String>{
      if (a.sourceProvider != null && a.sourceProvider!.isNotEmpty)
        ...a.sourceProvider!.split(' + '),
      if (b.sourceProvider != null && b.sourceProvider!.isNotEmpty)
        ...b.sourceProvider!.split(' + '),
    };

    final genres = <String>{
      ...a.genres.where((g) => g != 'General'),
      ...b.genres.where((g) => g != 'General'),
    }.toList();

    final alts = <String>{
      ...a.alternateTitles,
      ...b.alternateTitles,
      if (b.title.toLowerCase() != a.title.toLowerCase()) b.title,
    }.toList();

    final bestCover = aHasCover ? a.coverUrl : (bHasCover ? b.coverUrl : null);

    // Keep the richer title/author base (prefer non-"Unknown" author & cover)
    final bestAuthor = (a.author.toLowerCase().contains('unknown') &&
            !b.author.toLowerCase().contains('unknown'))
        ? b.author
        : a.author;

    return Book(
      id: aHasCover || !bHasCover ? a.id : b.id,
      title: a.title,
      author: bestAuthor,
      isbn: bestIsbn,
      format: a.format,
      shelf: a.shelf,
      totalUnits: bestUnits,
      currentUnit: a.currentUnit,
      genres: genres.isEmpty ? a.genres : genres.take(4).toList(),
      moods: {...a.moods, ...b.moods}.toList(),
      tropes: {...a.tropes, ...b.tropes}.toList(),
      contentWarnings: {...a.contentWarnings, ...b.contentWarnings}.toList(),
      pace: a.pace,
      publicationYear:
          a.publicationYear > 0 ? a.publicationYear : b.publicationYear,
      synopsis: bestSynopsis,
      coverPrimaryHex: a.coverPrimaryHex,
      coverAccentHex: a.coverAccentHex,
      coverMotif: a.coverMotif,
      coverUrl: bestCover,
      userRating: a.userRating ?? b.userRating,
      communityRating: useBRating ? b.communityRating : a.communityRating,
      ratingsCount: useBRating ? b.ratingsCount : a.ratingsCount,
      audioSpeed: a.audioSpeed,
      customLists: {...a.customLists, ...b.customLists}.toList(),
      finishedDate: a.finishedDate ?? b.finishedDate,
      recommendedBecause: a.recommendedBecause ?? b.recommendedBecause,
      inLibrary: a.inLibrary || b.inLibrary,
      language: a.language.isNotEmpty ? a.language : b.language,
      originalTitle: a.originalTitle ?? b.originalTitle,
      alternateTitles: alts,
      sourceProvider: providers.isEmpty ? a.sourceProvider : providers.join(' + '),
    );
  }

  static bool _hasRealSynopsis(String s) {
    final t = s.trim();
    if (t.isEmpty) return false;
    final lower = t.toLowerCase();
    return !lower.startsWith('fetched live from') &&
        !lower.startsWith('matched by isbn');
  }

  static String _cleanIsbn(String isbn) =>
      isbn.replaceAll(RegExp(r'[^0-9Xx]'), '');

  static String _titleAuthorKey(Book b) {
    final t = _stripLeadingArticle(_normalizeText(b.title));
    final a = _normalizeText(b.author).split(' ').lastOrNull ?? '';
    return '$t|$a';
  }

  static String _normalizeText(String s) {
    return s
        .toLowerCase()
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s]', unicode: true), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _stripLeadingArticle(String s) {
    return s.replaceFirst(RegExp(r'^(the|a|an)\s+'), '').trim();
  }

  static List<String> _tokenize(String s) {
    return s
        .split(' ')
        .where((w) => w.isNotEmpty && w.length > 1)
        .toList();
  }
}
