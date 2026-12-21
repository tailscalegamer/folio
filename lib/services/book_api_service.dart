import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/book.dart';

/// Swappable interface for fetching book metadata from external catalogs
/// (e.g., Open Library, Google Books, Hardcover, or a custom backend).
abstract class BookMetadataService {
  String get providerName;

  Future<List<Book>> searchBooks(String query, {int limit = 12});

  Future<Book?> fetchByIsbn(String isbn);
}

/// Free, no-API-key implementation backed by Open Library.
/// Gracefully returns empty/null on timeout or offline environments.
class OpenLibraryService implements BookMetadataService {
  OpenLibraryService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const _baseUrl = 'https://openlibrary.org';
  static const _timeout = Duration(seconds: 7);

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
  Future<List<Book>> searchBooks(String query, {int limit = 12}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    try {
      final uri = Uri.parse('$_baseUrl/search.json').replace(
        queryParameters: {
          'q': trimmed,
          'limit': '$limit',
          'fields': 'key,title,author_name,first_publish_year,isbn,number_of_pages_median,subject,ratings_average,ratings_count',
        },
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
        final subjects = (doc['subject'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .where((s) => s.length <= 22)
            .take(3)
            .toList();

        final rawKey = (doc['key'] as String? ?? 'ol_$i').replaceAll('/', '_');
        final palette = _palettes[title.hashCode.abs() % _palettes.length];
        final pages = (doc['number_of_pages_median'] as num?)?.toInt() ?? 300;
        final year = (doc['first_publish_year'] as num?)?.toInt() ?? 2020;
        final avgRating = (doc['ratings_average'] as num?)?.toDouble() ?? 4.0;
        final count = (doc['ratings_count'] as num?)?.toInt() ?? 0;

        results.add(
          Book(
            id: 'ol$rawKey',
            title: title,
            author: authors.isEmpty ? 'Unknown Author' : authors.first,
            isbn: isbns.isNotEmpty ? isbns.first : 'N/A',
            format: BookFormat.physical,
            shelf: ShelfStatus.tbr,
            totalUnits: pages.clamp(1, 2500),
            currentUnit: 0,
            genres: subjects.isEmpty ? const ['General'] : subjects,
            moods: const ['Reflective'],
            tropes: const [],
            contentWarnings: const [],
            pace: pages > 450
                ? ReadingPace.slow
                : (pages < 240 ? ReadingPace.fast : ReadingPace.medium),
            publicationYear: year,
            synopsis: 'Fetched live from Open Library.',
            coverPrimaryHex: palette.$1,
            coverAccentHex: palette.$2,
            coverMotif: CoverMotif.values[title.hashCode.abs() % CoverMotif.values.length],
            communityRating: avgRating.clamp(1.0, 5.0),
            ratingsCount: count,
            recommendedBecause: 'Open Library result',
            inLibrary: false,
          ),
        );
      }
      return results;
    } catch (_) {
      return const [];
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
      final authors = (entry['authors'] as List<dynamic>? ?? const [])
          .map((a) => (a as Map<String, dynamic>)['name']?.toString() ?? '')
          .where((n) => n.isNotEmpty)
          .toList();
      final subjects = (entry['subjects'] as List<dynamic>? ?? const [])
          .map((s) => (s as Map<String, dynamic>)['name']?.toString() ?? '')
          .where((n) => n.isNotEmpty && n.length <= 22)
          .take(3)
          .toList();
      final pages = (entry['number_of_pages'] as num?)?.toInt() ?? 300;
      final pubDate = entry['publish_date']?.toString() ?? '';
      final yearMatch = RegExp(r'\b(1[89]\d{2}|20\d{2})\b').firstMatch(pubDate);
      final year = int.tryParse(yearMatch?.group(0) ?? '') ?? DateTime.now().year;
      final palette = _palettes[title.hashCode.abs() % _palettes.length];

      return Book(
        id: 'ol_isbn_$cleaned',
        title: title,
        author: authors.isEmpty ? 'Unknown Author' : authors.first,
        isbn: cleaned,
        format: BookFormat.physical,
        shelf: ShelfStatus.tbr,
        totalUnits: pages.clamp(1, 2500),
        currentUnit: 0,
        genres: subjects.isEmpty ? const ['General'] : subjects,
        moods: const ['Reflective'],
        tropes: const [],
        contentWarnings: const [],
        pace: ReadingPace.medium,
        publicationYear: year,
        synopsis: 'Matched by ISBN from Open Library.',
        coverPrimaryHex: palette.$1,
        coverAccentHex: palette.$2,
        coverMotif: CoverMotif.values[title.hashCode.abs() % CoverMotif.values.length],
        communityRating: 4.1,
        ratingsCount: 0,
        recommendedBecause: 'Matched via ISBN',
        inLibrary: false,
      );
    } catch (_) {
      return null;
    }
  }
}
