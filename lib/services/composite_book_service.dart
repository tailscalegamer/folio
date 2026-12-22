import '../models/book.dart';
import 'anilist_service.dart';
import 'book_api_service.dart';
import 'google_books_service.dart';

/// Multi-provider router combining:
/// - **AniList** (no key) for Light Novels, Manga, Manhwa & Manhua
/// - **Google Books** (optional in-app key) for Bangla & multilingual books
/// - **Open Library** (no key) as ISBN & classics fallback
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
      ? 'Google Books · AniList · Open Library'
      : 'AniList · Open Library (Google Books optional)';

  @override
  String get coversProviderName => _googleBooks.hasApiKey
      ? 'Google Books · AniList · Open Library Covers'
      : 'AniList & Open Library Covers';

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
      if (aniResults.length >= 6) return aniResults;
      // Supplement with Google Books for licensed print/LN editions if needed
      final gbResults = await _googleBooks.searchBooks(
        trimmed,
        limit: 6,
        languageCode: languageCode,
        mode: mode,
      );
      return _dedupe([...aniResults, ...gbResults]);
    }

    // Books mode: query Google Books + Open Library in parallel and deduplicate.
    // Prioritizes Google Books results (stronger Bangla & cover quality).
    final futures = await Future.wait<List<Book>>([
      _googleBooks.searchBooks(
        trimmed,
        limit: limit,
        languageCode: languageCode,
        mode: mode,
      ),
      _openLibrary.searchBooks(
        trimmed,
        limit: limit,
        languageCode: languageCode,
        mode: mode,
      ),
    ]);

    return _dedupe([...futures[0], ...futures[1]]);
  }

  @override
  Future<Book?> fetchByIsbn(String isbn) async {
    final gb = await _googleBooks.fetchByIsbn(isbn);
    if (gb != null) return gb;
    return _openLibrary.fetchByIsbn(isbn);
  }

  List<Book> _dedupe(List<Book> input) {
    final seenIsbns = <String>{};
    final seenTitleAuthor = <String>{};
    final out = <Book>[];

    for (final b in input) {
      final cleanIsbn = b.isbn.replaceAll(RegExp(r'[^0-9Xx]'), '');
      final key =
          '${b.title.toLowerCase().trim()}|${b.author.toLowerCase().trim()}';
      if (cleanIsbn.length >= 10 && seenIsbns.contains(cleanIsbn)) continue;
      if (seenTitleAuthor.contains(key)) continue;

      if (cleanIsbn.length >= 10) seenIsbns.add(cleanIsbn);
      seenTitleAuthor.add(key);
      out.add(b);
    }
    return out;
  }
}
