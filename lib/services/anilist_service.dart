import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/book.dart';
import 'book_api_service.dart';

/// Free, no-API-key GraphQL client for **Light Novels, Manga, Manhwa & Manhua**
/// backed by AniList (`https://graphql.anilist.co`).
///
/// Cleanly separates English display titles, Romaji transliterations, Native
/// script titles (Japanese/Korean/Chinese), and synonyms so searches never get
/// stuck returning untranslated Japanese titles.
class AniListService implements BookMetadataService {
  AniListService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const _endpoint = 'https://graphql.anilist.co';
  static const _timeout = Duration(seconds: 10);

  static const _palettes = [
    (0xFF3E4A6D, 0xFFE9C46A),
    (0xFF4A313D, 0xFFE6CCB2),
    (0xFF2B4C4A, 0xFFD9C3A3),
    (0xFF8C3B2F, 0xFFF2CC8F),
    (0xFF283655, 0xFFF4A261),
  ];

  static const _query = r'''
query ($search: String!, $perPage: Int!) {
  Page(page: 1, perPage: $perPage) {
    media(search: $search, type: MANGA, sort: [SEARCH_MATCH, POPULARITY_DESC]) {
      id
      format
      countryOfOrigin
      title {
        english
        romaji
        native
      }
      synonyms
      description(asHtml: false)
      chapters
      volumes
      averageScore
      popularity
      genres
      startDate {
        year
      }
      coverImage {
        large
        extraLarge
      }
      staff(perPage: 4) {
        edges {
          role
          node {
            name {
              full
            }
          }
        }
      }
    }
  }
}
''';

  @override
  String get providerName => 'AniList';

  @override
  String get coversProviderName => 'AniList Covers';

  @override
  Future<List<Book>> searchBooks(
    String query, {
    int limit = 16,
    String? languageCode,
    SearchMode mode = SearchMode.lightNovelsAndManga,
  }) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const [];

    try {
      final resp = await _client
          .post(
            Uri.parse(_endpoint),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'query': _query,
              'variables': {'search': trimmed, 'perPage': limit},
            }),
          )
          .timeout(_timeout);
      if (resp.statusCode != 200) return const [];

      final root = jsonDecode(resp.body) as Map<String, dynamic>;
      final mediaList =
          (((root['data'] as Map<String, dynamic>?)?['Page']
                  as Map<String, dynamic>?)?['media'] as List<dynamic>?) ??
              const [];

      final results = <Book>[];
      for (final raw in mediaList) {
        final item = raw as Map<String, dynamic>;
        final id = item['id'];
        final titleMap = item['title'] as Map<String, dynamic>? ?? const {};
        final english = (titleMap['english'] as String?)?.trim();
        final romaji = (titleMap['romaji'] as String?)?.trim();
        final native = (titleMap['native'] as String?)?.trim();

        final displayTitle = (english != null && english.isNotEmpty)
            ? english
            : (romaji != null && romaji.isNotEmpty
                ? romaji
                : (native ?? 'Untitled'));

        final alts = <String>{
          if (romaji != null && romaji.isNotEmpty && romaji != displayTitle)
            romaji,
          if (english != null && english.isNotEmpty && english != displayTitle)
            english,
          ...((item['synonyms'] as List<dynamic>? ?? const [])
              .map((s) => s.toString().trim())
              .where((s) => s.isNotEmpty && s != displayTitle)
              .take(4)),
        }.toList();

        final staffEdges =
            ((item['staff'] as Map<String, dynamic>?)?['edges'] as List?) ??
                const [];
        String author = 'Unknown Creator';
        for (final edge in staffEdges) {
          final map = edge as Map<String, dynamic>;
          final role = (map['role'] as String? ?? '').toLowerCase();
          final name = ((map['node'] as Map<String, dynamic>?)?['name']
                  as Map<String, dynamic>?)?['full']
              ?.toString();
          if (name != null && name.isNotEmpty) {
            if (role.contains('story') || role.contains('original')) {
              author = name;
              break;
            }
            if (author == 'Unknown Creator') author = name;
          }
        }

        final formatStr = (item['format'] as String? ?? '').toUpperCase();
        final isLightNovel = formatStr == 'NOVEL';
        final country = (item['countryOfOrigin'] as String? ?? 'JP').toUpperCase();
        final originLang = country == 'KR'
            ? 'ko'
            : (country == 'CN' || country == 'TW' ? 'zh' : 'ja');

        final chapters = (item['chapters'] as num?)?.toInt();
        final volumes = (item['volumes'] as num?)?.toInt();
        final totalUnits = isLightNovel
            ? (volumes != null && volumes > 0 ? volumes : (chapters ?? 1))
            : (chapters != null && chapters > 0
                ? chapters
                : (volumes != null && volumes > 0 ? volumes * 8 : 24));

        final genres = (item['genres'] as List<dynamic>? ?? const [])
            .map((g) => g.toString())
            .toList();
        if (isLightNovel && !genres.contains('Light Novel')) {
          genres.insert(0, 'Light Novel');
        } else if (!isLightNovel && !genres.contains('Manga')) {
          genres.insert(
            0,
            country == 'KR' ? 'Manhwa' : (country == 'CN' ? 'Manhua' : 'Manga'),
          );
        }

        final score = (item['averageScore'] as num?)?.toDouble() ?? 0.0;
        final rating = score > 0 ? (score / 20.0).clamp(1.0, 5.0) : 0.0;
        final pop = (item['popularity'] as num?)?.toInt() ?? 0;
        final year = ((item['startDate'] as Map<String, dynamic>?)?['year']
                as num?)
            ?.toInt() ??
            DateTime.now().year;

        final coverMap = item['coverImage'] as Map<String, dynamic>? ?? const {};
        final coverUrl = (coverMap['large'] as String?) ??
            (coverMap['extraLarge'] as String?);

        final rawDesc = (item['description'] as String?) ?? '';
        final synopsis = _cleanDescription(rawDesc).isEmpty
            ? 'Fetched live from AniList.'
            : _cleanDescription(rawDesc);

        final palette =
            _palettes[displayTitle.hashCode.abs() % _palettes.length];

        results.add(
          Book(
            id: 'al_$id',
            title: displayTitle,
            author: author,
            isbn: '',
            format: isLightNovel ? BookFormat.ebook : BookFormat.comic,
            shelf: ShelfStatus.tbr,
            totalUnits: totalUnits.clamp(1, 5000),
            currentUnit: 0,
            genres: genres.take(4).toList(),
            moods: const [],
            tropes: const [],
            contentWarnings: const [],
            pace: ReadingPace.fast,
            publicationYear: year,
            synopsis: synopsis,
            coverPrimaryHex: palette.$1,
            coverAccentHex: palette.$2,
            coverMotif: CoverMotif
                .values[displayTitle.hashCode.abs() % CoverMotif.values.length],
            coverUrl: coverUrl,
            communityRating: rating,
            ratingsCount: pop,
            recommendedBecause: isLightNovel ? 'AniList Light Novel' : 'AniList',
            inLibrary: false,
            language: originLang,
            originalTitle: native,
            alternateTitles: alts,
            sourceProvider: 'AniList',
          ),
        );
      }
      return results;
    } catch (_) {
      return const [];
    }
  }

  @override
  Future<Book?> fetchByIsbn(String isbn) async => null;

  static String _cleanDescription(String input) {
    return input
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&#039;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
  }
}
