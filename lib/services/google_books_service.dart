import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/book.dart';
import 'book_api_service.dart';

/// Client for Google Books API (`https://www.googleapis.com/books/v1/volumes`).
///
/// Offers markedly better coverage for **Bangla (`bn`)** and other non-English
/// scripts, descriptions, and cover thumbnails. Reads the user's optional API
/// key locally from app settings (never committed to source control).
class GoogleBooksService implements BookMetadataService {
  GoogleBooksService({
    required String Function() apiKeyProvider,
    http.Client? client,
  })  : _apiKeyProvider = apiKeyProvider, // ignore: prefer_initializing_formals
        _client = client ?? http.Client();

  final String Function() _apiKeyProvider;
  final http.Client _client;
  static const _baseUrl = 'https://www.googleapis.com/books/v1/volumes';
  static const _timeout = Duration(seconds: 9);

  static const _palettes = [
    (0xFF2B5243, 0xFFE5C896),
    (0xFF8C3B2F, 0xFFF2CC8F),
    (0xFF3E4A6D, 0xFFD9C3A3),
    (0xFF4A313D, 0xFFE6CCB2),
    (0xFF354F5E, 0xFFCAD2C5),
  ];

  bool get hasApiKey => _apiKeyProvider().trim().isNotEmpty;

  @override
  String get providerName => 'Google Books';

  @override
  String get coversProviderName => 'Google Books Covers';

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
        'maxResults': '${limit.clamp(1, 40)}',
        'printType': 'books',
      };
      if (languageCode != null && languageCode.trim().isNotEmpty) {
        params['langRestrict'] = languageCode.trim();
      }
      final key = _apiKeyProvider().trim();
      if (key.isNotEmpty) {
        params['key'] = key;
      }

      final uri = Uri.parse(_baseUrl).replace(queryParameters: params);
      final resp = await _client.get(uri).timeout(_timeout);
      if (resp.statusCode != 200) return const [];

      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final items = (data['items'] as List<dynamic>? ?? const []);
      return items
          .map((raw) => _parseVolume(raw as Map<String, dynamic>))
          .whereType<Book>()
          .toList();
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<Book?> fetchByIsbn(String isbn) async {
    final cleaned = isbn.replaceAll(RegExp(r'[^0-9Xx]'), '');
    if (cleaned.length < 10) return null;

    final matches = await searchBooks('isbn:$cleaned', limit: 3);
    if (matches.isEmpty) return null;
    return matches.first;
  }

  Book? _parseVolume(Map<String, dynamic> item) {
    final id = item['id']?.toString();
    final info = item['volumeInfo'] as Map<String, dynamic>?;
    if (id == null || info == null) return null;

    final title = (info['title'] as String?)?.trim();
    if (title == null || title.isEmpty) return null;

    final subtitle = (info['subtitle'] as String?)?.trim();
    final authors = (info['authors'] as List<dynamic>? ?? const [])
        .map((a) => a.toString())
        .toList();
    final categories = (info['categories'] as List<dynamic>? ?? const [])
        .map((c) => c.toString())
        .take(3)
        .toList();
    final pages = (info['pageCount'] as num?)?.toInt() ?? 0;
    final avgRating = (info['averageRating'] as num?)?.toDouble() ?? 0.0;
    final ratingsCount = (info['ratingsCount'] as num?)?.toInt() ?? 0;
    final lang = (info['language'] as String?)?.trim() ?? '';
    final pubDate = info['publishedDate']?.toString() ?? '';
    final yearMatch = RegExp(r'\b(1[89]\d{2}|20\d{2})\b').firstMatch(pubDate);
    final year = int.tryParse(yearMatch?.group(0) ?? '') ?? DateTime.now().year;

    final ids = (info['industryIdentifiers'] as List<dynamic>? ?? const []);
    String isbn = '';
    for (final rawId in ids) {
      final map = rawId as Map<String, dynamic>;
      final type = map['type']?.toString() ?? '';
      final val = map['identifier']?.toString() ?? '';
      if (type == 'ISBN_13' && val.isNotEmpty) {
        isbn = val;
        break;
      }
      if (type == 'ISBN_10' && isbn.isEmpty) isbn = val;
    }

    String? coverUrl;
    final imgLinks = info['imageLinks'] as Map<String, dynamic>?;
    if (imgLinks != null) {
      final rawUrl = (imgLinks['thumbnail'] as String?) ??
          (imgLinks['smallThumbnail'] as String?);
      if (rawUrl != null && rawUrl.isNotEmpty) {
        coverUrl = rawUrl.replaceFirst('http://', 'https://');
      }
    }

    final description = (info['description'] as String?)?.trim() ??
        (subtitle ?? 'Fetched live from Google Books.');

    final palette = _palettes[title.hashCode.abs() % _palettes.length];

    return Book(
      id: 'gb_$id',
      title: title,
      author: authors.isEmpty ? 'Unknown Author' : authors.first,
      isbn: isbn,
      format: BookFormat.physical,
      shelf: ShelfStatus.tbr,
      totalUnits: pages > 0 ? pages.clamp(1, 4000) : 250,
      currentUnit: 0,
      genres: categories.isEmpty ? const ['General'] : categories,
      moods: const [],
      tropes: const [],
      contentWarnings: const [],
      pace: pages > 450
          ? ReadingPace.slow
          : (pages > 0 && pages < 240 ? ReadingPace.fast : ReadingPace.medium),
      publicationYear: year,
      synopsis: description,
      coverPrimaryHex: palette.$1,
      coverAccentHex: palette.$2,
      coverMotif:
          CoverMotif.values[title.hashCode.abs() % CoverMotif.values.length],
      coverUrl: coverUrl,
      communityRating: avgRating > 0 ? avgRating.clamp(1.0, 5.0) : 0.0,
      ratingsCount: ratingsCount,
      recommendedBecause: 'Google Books',
      inLibrary: false,
      language: lang,
      alternateTitles: subtitle != null && subtitle.isNotEmpty ? [subtitle] : const [],
      sourceProvider: 'Google Books',
    );
  }
}
