import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/book.dart';

enum SearchMode {
  books,
  lightNovelsAndManga,
}

extension SearchModeX on SearchMode {
  String get label {
    switch (this) {
      case SearchMode.books:
        return 'Books';
      case SearchMode.lightNovelsAndManga:
        return 'LN & Manga';
    }
  }
}

/// Swappable interface for fetching book metadata & cover thumbnails from
/// external catalogs (Google Books, AniList, Open Library, or custom API).
abstract class BookMetadataService {
  String get providerName;

  String get coversProviderName;

  Future<List<Book>> searchBooks(
    String query, {
    int limit = 16,
    String? languageCode,
    SearchMode mode = SearchMode.books,
  });

  Future<Book?> fetchByIsbn(String isbn);
}

/// Free, no-API-key implementation backed by Open Library + Open Library Covers API.
/// Returns real cover thumbnail URLs (`cover_i` and ISBN fallbacks) and
/// gracefully returns empty/null on timeout or offline environments.
class OpenLibraryService implements BookMetadataService {
  OpenLibraryService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const _baseUrl = 'https://openlibrary.org';
  static const _coversBaseUrl = 'https://covers.openlibrary.org';
  static const _timeout = Duration(seconds: 9);

  static const _palettes = [
    (0xFF2B5243, 0xFFE5C896),
    (0xFF8C3B2F, 0xFFF2CC8F),
    (0xFF3E4A6D, 0xFFD9C3A3),
    (0xFF4A313D, 0xFFE6CCB2),
    (0xFF354F5E, 0xFFCAD2C5),
    (0xFF5D2A42, 0xFFF4D35E),
  ];

  @override
  String get providerName => 'Open Library';

  @override
  String get coversProviderName => 'Open Library Covers API';

  static String? coverUrlFromId(int? coverId, {String size = 'M'}) {
    if (coverId == null || coverId <= 0) return null;
    return '$_coversBaseUrl/b/id/$coverId-$size.jpg';
  }

  static String? coverUrlFromIsbn(String isbn, {String size = 'M'}) {
    final cleaned = isbn.replaceAll(RegExp(r'[^0-9Xx]'), '');
    if (cleaned.length < 10) return null;
    return '$_coversBaseUrl/b/isbn/$cleaned-$size.jpg?default=false';
  }

  @override
  Future<List<Book>> searchBooks(
    String query, {
    int limit = 16,
    String? languageCode,
    SearchMode mode = SearchMode.books,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    try {
      final params = <String, String>{
        'q': trimmed,
        'limit': '$limit',
        'fields':
            'key,title,author_name,first_publish_year,isbn,cover_i,number_of_pages_median,subject,ratings_average,ratings_count,first_sentence,language',
      };
      // Open Library uses ISO 639-2/B codes for its `language` parameter.
      final olLang = _toOpenLibraryLang(languageCode);
      if (olLang != null) {
        params['language'] = olLang;
      }

      final uri = Uri.parse('$_baseUrl/search.json').replace(
        queryParameters: params,
      );
      final resp = await _client.get(uri).timeout(_timeout);
      if (resp.statusCode != 200) return const [];

      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final docs = (data['docs'] as List<dynamic>? ?? const []);

      final results = <Book>[];
      for (int i = 0; i < docs.length; i++) {
        final doc = docs[i] as Map<String, dynamic>;
        final title = (doc['title'] as String?)?.trim();
        if (title == null || title.isEmpty) continue;

        final authors = (doc['author_name'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList();
        final isbns = (doc['isbn'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList();
        final primaryIsbn = isbns.isNotEmpty ? isbns.first : '';
        final coverId = (doc['cover_i'] as num?)?.toInt();
        final coverUrl =
            coverUrlFromId(coverId, size: 'M') ?? coverUrlFromIsbn(primaryIsbn);

        final subjects = (doc['subject'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .where((s) => s.length <= 24)
            .take(3)
            .toList();

        final firstSentenceRaw = doc['first_sentence'];
        String synopsis = 'Fetched live from Open Library.';
        if (firstSentenceRaw is List && firstSentenceRaw.isNotEmpty) {
          synopsis = firstSentenceRaw.first.toString();
        } else if (firstSentenceRaw is String && firstSentenceRaw.isNotEmpty) {
          synopsis = firstSentenceRaw;
        }

        final rawKey = (doc['key'] as String? ?? 'ol_$i').replaceAll('/', '_');
        final palette = _palettes[title.hashCode.abs() % _palettes.length];
        final pages = (doc['number_of_pages_median'] as num?)?.toInt() ?? 0;
        final year = (doc['first_publish_year'] as num?)?.toInt() ?? 0;
        final avgRating = (doc['ratings_average'] as num?)?.toDouble() ?? 0.0;
        final count = (doc['ratings_count'] as num?)?.toInt() ?? 0;

        results.add(
          Book(
            id: 'ol$rawKey',
            title: title,
            author: authors.isEmpty ? 'Unknown Author' : authors.first,
            isbn: primaryIsbn,
            format: mode == SearchMode.lightNovelsAndManga
                ? BookFormat.comic
                : BookFormat.physical,
            shelf: ShelfStatus.tbr,
            totalUnits: pages > 0 ? pages.clamp(1, 3000) : 250,
            currentUnit: 0,
            genres: subjects.isEmpty ? const ['General'] : subjects,
            moods: const [],
            tropes: const [],
            contentWarnings: const [],
            pace: pages > 450
                ? ReadingPace.slow
                : (pages > 0 && pages < 240
                    ? ReadingPace.fast
                    : ReadingPace.medium),
            publicationYear: year > 0 ? year : DateTime.now().year,
            synopsis: synopsis,
            coverPrimaryHex: palette.$1,
            coverAccentHex: palette.$2,
            coverMotif:
                CoverMotif.values[title.hashCode.abs() % CoverMotif.values.length],
            coverUrl: coverUrl,
            communityRating: avgRating > 0 ? avgRating.clamp(1.0, 5.0) : 0.0,
            ratingsCount: count,
            recommendedBecause: 'Open Library',
            inLibrary: false,
            language: languageCode ?? '',
            sourceProvider: 'Open Library',
          ),
        );
      }
      return results;
    } catch (_) {
      return const [];
    }
  }

  static String? _toOpenLibraryLang(String? iso2) {
    switch (iso2) {
      case 'bn':
        return 'ben';
      case 'en':
        return 'eng';
      case 'ja':
        return 'jpn';
      case 'ko':
        return 'kor';
      case 'zh':
        return 'chi';
      case 'hi':
        return 'hin';
      case 'ar':
        return 'ara';
      case 'fr':
        return 'fre';
      case 'es':
        return 'spa';
      default:
        return null;
    }
  }

  @override
  Future<Book?> fetchByIsbn(String isbn) async {
    final cleaned = isbn.replaceAll(RegExp(r'[^0-9Xx]'), '');
    if (cleaned.length < 10) return null;

    try {
      final bibKey = 'ISBN:$cleaned';
      final uri = Uri.parse('$_baseUrl/api/books').replace(
        queryParameters: {
          'bibkeys': bibKey,
          'format': 'json',
          'jscmd': 'data',
        },
      );
      final resp = await _client.get(uri).timeout(_timeout);
      if (resp.statusCode != 200) return null;

      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final entry = data[bibKey] as Map<String, dynamic>?;
      if (entry == null) return null;

      final title = (entry['title'] as String?)?.trim() ?? 'Untitled';
      final subtitle = (entry['subtitle'] as String?)?.trim() ?? '';
      final authors = (entry['authors'] as List<dynamic>? ?? const [])
          .map((a) => (a as Map<String, dynamic>)['name']?.toString() ?? '')
          .where((n) => n.isNotEmpty)
          .toList();
      final subjects = (entry['subjects'] as List<dynamic>? ?? const [])
          .map((s) => (s as Map<String, dynamic>)['name']?.toString() ?? '')
          .where((n) => n.isNotEmpty && n.length <= 24)
          .take(3)
          .toList();

      String? coverUrl;
      final coverMap = entry['cover'] as Map<String, dynamic>?;
      if (coverMap != null) {
        coverUrl = (coverMap['medium'] as String?) ??
            (coverMap['large'] as String?) ??
            (coverMap['small'] as String?);
      }
      coverUrl ??= coverUrlFromIsbn(cleaned);

      String synopsis = subtitle.isNotEmpty
          ? subtitle
          : 'Matched by ISBN $cleaned from Open Library.';
      final notes = entry['notes']?.toString();
      if (notes != null && notes.isNotEmpty) {
        synopsis = notes;
      } else {
        final excerpts = entry['excerpts'] as List<dynamic>?;
        if (excerpts != null && excerpts.isNotEmpty) {
          final first = excerpts.first as Map<String, dynamic>?;
          final text = first?['text']?.toString();
          if (text != null && text.isNotEmpty) synopsis = text;
        }
      }

      final pages = (entry['number_of_pages'] as num?)?.toInt() ?? 0;
      final pubDate = entry['publish_date']?.toString() ?? '';
      final yearMatch = RegExp(r'\b(1[89]\d{2}|20\d{2})\b').firstMatch(pubDate);
      final year =
          int.tryParse(yearMatch?.group(0) ?? '') ?? DateTime.now().year;
      final palette = _palettes[title.hashCode.abs() % _palettes.length];

      return Book(
        id: 'ol_isbn_$cleaned',
        title: title,
        author: authors.isEmpty ? 'Unknown Author' : authors.first,
        isbn: cleaned,
        format: BookFormat.physical,
        shelf: ShelfStatus.tbr,
        totalUnits: pages > 0 ? pages.clamp(1, 3000) : 250,
        currentUnit: 0,
        genres: subjects.isEmpty ? const ['General'] : subjects,
        moods: const [],
        tropes: const [],
        contentWarnings: const [],
        pace: ReadingPace.medium,
        publicationYear: year,
        synopsis: synopsis,
        coverPrimaryHex: palette.$1,
        coverAccentHex: palette.$2,
        coverMotif:
            CoverMotif.values[title.hashCode.abs() % CoverMotif.values.length],
        coverUrl: coverUrl,
        communityRating: 0.0,
        ratingsCount: 0,
        recommendedBecause: 'ISBN lookup',
        inLibrary: false,
        sourceProvider: 'Open Library',
      );
    } catch (_) {
      return null;
    }
  }
}
