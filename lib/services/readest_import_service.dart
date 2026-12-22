import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../models/book.dart';

/// Per-book reading stats imported from a Readest backup or statistics JSON.
class ReadestBookStats {
  const ReadestBookStats({
    this.totalMinutes = 0,
    this.totalPages = 0,
    this.sessionsCount = 0,
    this.lastReadAt,
  });

  final int totalMinutes;
  final int totalPages;
  final int sessionsCount;
  final DateTime? lastReadAt;

  Map<String, dynamic> toJson() => {
        'totalMinutes': totalMinutes,
        'totalPages': totalPages,
        'sessionsCount': sessionsCount,
        'lastReadAt': lastReadAt?.toIso8601String(),
      };

  factory ReadestBookStats.fromJson(Map<String, dynamic> json) =>
      ReadestBookStats(
        totalMinutes: (json['totalMinutes'] as int?) ?? 0,
        totalPages: (json['totalPages'] as int?) ?? 0,
        sessionsCount: (json['sessionsCount'] as int?) ?? 0,
        lastReadAt: json['lastReadAt'] != null
            ? DateTime.tryParse(json['lastReadAt'].toString())
            : null,
      );
}

class ParsedReadestBook {
  const ParsedReadestBook({
    required this.externalId,
    required this.title,
    required this.author,
    this.isbn = '',
    this.format = BookFormat.ebook,
    this.progressFraction = 0.0,
    this.totalUnits = 300,
    this.explicitStatus,
    this.tags = const [],
    this.language = '',
    this.publicationYear = 2024,
    this.synopsis = '',
    this.coverUrl,
    this.finishedDate,
    this.quotes = const [],
    this.stats,
    this.source = 'Readest',
  });

  final String externalId;
  final String title;
  final String author;
  final String isbn;
  final BookFormat format;
  /// 0.0 .. 1.0
  final double progressFraction;
  final int totalUnits;
  final ShelfStatus? explicitStatus;
  final List<String> tags;
  final String language;
  final int publicationYear;
  final String synopsis;
  final String? coverUrl;
  final DateTime? finishedDate;
  final List<ParsedReadestQuote> quotes;
  final ReadestBookStats? stats;
  final String source;
}

class ParsedReadestQuote {
  const ParsedReadestQuote({
    required this.text,
    this.personalNote = '',
    this.locationLabel = 'Readest highlight',
    this.tags = const ['Readest'],
    this.createdAt,
  });

  final String text;
  final String personalNote;
  final String locationLabel;
  final List<String> tags;
  final DateTime? createdAt;
}

class ParsedReadestSession {
  const ParsedReadestSession({
    required this.externalBookId,
    required this.bookTitle,
    required this.date,
    required this.minutesSpent,
    required this.pagesRead,
  });

  final String externalBookId;
  final String bookTitle;
  final DateTime date;
  final int minutesSpent;
  final int pagesRead;
}

class ReadestParseBundle {
  const ReadestParseBundle({
    this.books = const [],
    this.sessions = const [],
    this.bookStats = const {},
    this.notices = const [],
  });

  final List<ParsedReadestBook> books;
  final List<ParsedReadestSession> sessions;
  /// Keyed by external book hash/id OR normalized title.
  final Map<String, ReadestBookStats> bookStats;
  final List<String> notices;
}

/// Pure-Dart parser for Readest Obsidian Markdown notes, Readest `.zip` backups,
/// `library.json`, per-book `config.json`, and real `statistics.json` exports
/// (`books` + raw page-turn `events`).
class ReadestImportService {
  static String normalizeKey(String value) => value
      .toLowerCase()
      .replaceAll(
        RegExp(r'[^a-z0-9\u0980-\u09ff\u3040-\u30ff\u4e00-\u9faf]+'),
        ' ',
      )
      .trim();

  /// Strips noisy edition/translator tags so online cover/synopsis lookup hits.
  static String cleanTitleForSearch(String title) {
    return title
        .replaceAll(RegExp(r'\s*\([^)]*\)'), '')
        .replaceAll(RegExp(r'\s*\[[^\]]*\]'), '')
        .replaceAll(RegExp(r'\s*[-–:]\s*(unabridged|translated|edition).*$', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static ShelfStatus resolveShelf({
    required double progressFraction,
    ShelfStatus? explicitStatus,
    int autoFinishThresholdPercent = 95,
  }) {
    if (explicitStatus == ShelfStatus.finished) return ShelfStatus.finished;
    if (explicitStatus == ShelfStatus.dnf) return ShelfStatus.dnf;
    final pct = (progressFraction.clamp(0.0, 1.0) * 100).round();
    if (pct >= autoFinishThresholdPercent.clamp(80, 100)) {
      return ShelfStatus.finished;
    }
    if (pct > 0 || explicitStatus == ShelfStatus.reading) {
      return ShelfStatus.reading;
    }
    return ShelfStatus.tbr;
  }

  /// Parses one Readest-generated Obsidian Markdown note into a book + quotes.
  static ParsedReadestBook? parseObsidianMarkdown(
    String content, {
    String fallbackTitle = '',
  }) {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return null;

    final frontmatter = <String, dynamic>{};
    String body = trimmed;

    if (trimmed.startsWith('---')) {
      final endIdx = trimmed.indexOf('\n---', 3);
      if (endIdx != -1) {
        final rawYaml = trimmed.substring(3, endIdx).trim();
        frontmatter.addAll(_parseSimpleYaml(rawYaml));
        body = trimmed.substring(endIdx + 4).trim();
      }
    }

    final title = _firstNonEmpty([
      frontmatter['title']?.toString(),
      _extractH1(body),
      fallbackTitle.replaceAll(RegExp(r'\.md$', caseSensitive: false), ''),
    ]);
    if (title.isEmpty) return null;

    final author = _firstNonEmpty([
      _flattenYamlValue(frontmatter['author']),
      _flattenYamlValue(frontmatter['authors']),
      'Unknown author',
    ]);

    final rawProgress = frontmatter['progress'] ??
        frontmatter['progress_percent'] ??
        frontmatter['percentage'];
    final progress = _parseProgressFraction(rawProgress);

    final rawStatus =
        (frontmatter['readingStatus'] ?? frontmatter['status'] ?? '')
            .toString();
    final explicitStatus = _parseStatus(rawStatus);

    final tags = _parseStringList(frontmatter['tags']);
    final inferredStatus = explicitStatus ??
        (tags.any((t) =>
                t.toLowerCase().contains('finished') ||
                t.toLowerCase() == 'read' ||
                t.toLowerCase().contains('completed'))
            ? ShelfStatus.finished
            : null);

    final rawId = _firstNonEmpty([
      frontmatter['readest_book_id']?.toString(),
      frontmatter['readest-hash']?.toString(),
      frontmatter['book_hash']?.toString(),
      frontmatter['bookMd5']?.toString(),
      frontmatter['hash']?.toString(),
      frontmatter['id']?.toString(),
    ]);
    final externalId = rawId.isNotEmpty
        ? 'readest_$rawId'
        : 'readest_md_${normalizeKey(title).replaceAll(' ', '_')}';

    final isbn = _firstNonEmpty([frontmatter['isbn']?.toString()]);
    final cover = _firstNonEmpty([
      frontmatter['cover']?.toString(),
      frontmatter['coverUrl']?.toString(),
      frontmatter['coverImageUrl']?.toString(),
    ]);
    final coverUrl =
        cover.startsWith('http://') || cover.startsWith('https://')
            ? cover
            : null;
    final totalUnits = _parsePositiveInt(
          frontmatter['pages'] ?? frontmatter['totalPages'],
        ) ??
        300;
    final format = _parseFormat(frontmatter['format']?.toString() ?? 'epub');
    final quotes = _extractMarkdownQuotes(body);

    return ParsedReadestBook(
      externalId: externalId,
      title: title,
      author: author,
      isbn: isbn,
      format: format,
      progressFraction: progress,
      totalUnits: totalUnits,
      explicitStatus: inferredStatus,
      tags: tags.where((t) => !t.toLowerCase().startsWith('reading/')).toList(),
      coverUrl: coverUrl,
      quotes: quotes,
      source: 'Readest Obsidian',
    );
  }

  /// Parses a Readest Backup `.zip` archive in memory without loading ebook bytes.
  static ReadestParseBundle parseReadestZip(Uint8List bytes) {
    final archive = ZipDecoder().decodeBytes(bytes);
    final booksByKey = <String, ParsedReadestBook>{};
    final configsByDir = <String, Map<String, dynamic>>{};
    final coverBytesByDir = <String, Uint8List>{};
    final sessions = <ParsedReadestSession>[];
    final statsMap = <String, ReadestBookStats>{};
    final notices = <String>[];
    bool sawSqlite = false;

    for (final file in archive) {
      if (!file.isFile) continue;
      final lower = file.name.toLowerCase();

      // Skip heavy book payloads so large backups parse quickly.
      if (lower.endsWith('.epub') ||
          lower.endsWith('.pdf') ||
          lower.endsWith('.mobi') ||
          lower.endsWith('.azw3') ||
          lower.endsWith('.cbz') ||
          lower.endsWith('.fb2')) {
        continue;
      }

      if (lower.endsWith('.sqlite') ||
          lower.endsWith('.sqlite3') ||
          lower.endsWith('.db')) {
        sawSqlite = true;
        continue;
      }

      if (lower.endsWith('library.json') || lower.endsWith('books.json')) {
        final text = _decodeUtf8(file.content);
        final parsed = parseReadestLibraryJson(text);
        for (final b in parsed.books) {
          booksByKey[b.externalId] = b;
        }
        notices.addAll(parsed.notices);
        continue;
      }

      if (lower.endsWith('statistics.json') ||
          (lower.contains('stat') && lower.endsWith('.json'))) {
        final text = _decodeUtf8(file.content);
        final parsed = parseReadestStatisticsJson(text);
        sessions.addAll(parsed.sessions);
        statsMap.addAll(parsed.bookStats);
        for (final b in parsed.books) {
          booksByKey.putIfAbsent(b.externalId, () => b);
        }
        notices.addAll(parsed.notices);
        continue;
      }

      if (lower.endsWith('config.json')) {
        final text = _decodeUtf8(file.content);
        final dir = _parentDir(file.name);
        try {
          final decoded = jsonDecode(text);
          if (decoded is Map<String, dynamic>) {
            configsByDir[dir] = decoded;
          }
        } catch (_) {}
        continue;
      }

      if (lower.endsWith('cover.png') ||
          lower.endsWith('cover.jpg') ||
          lower.endsWith('cover.jpeg')) {
        final raw = file.content;
        // Keep embedded data-URI covers modest so SharedPreferences stays fast.
        if (raw.length <= 180 * 1024) {
          coverBytesByDir[_parentDir(file.name)] = raw;
        }
        continue;
      }
    }

    // Merge per-book config.json (progress, annotations, reading status) + covers.
    configsByDir.forEach((dir, cfg) {
      final hash = _folderLeaf(dir);
      final key = 'readest_$hash';
      final existing = booksByKey[key];
      final cfgProgress = _parseProgressFraction(
        cfg['progress'] ?? cfg['readingProgress'] ?? cfg['percentage'],
      );
      final cfgStatus = _parseStatus(
        (cfg['readingStatus'] ?? cfg['status'] ?? '').toString(),
      );
      final cfgQuotes = _extractJsonAnnotations(cfg);
      final coverBytes = coverBytesByDir[dir];
      final coverDataUri = coverBytes != null
          ? 'data:image/png;base64,${base64Encode(coverBytes)}'
          : null;

      if (existing != null) {
        booksByKey[key] = ParsedReadestBook(
          externalId: existing.externalId,
          title: existing.title,
          author: existing.author,
          isbn: existing.isbn,
          format: existing.format,
          progressFraction: cfgProgress > existing.progressFraction
              ? cfgProgress
              : existing.progressFraction,
          totalUnits: existing.totalUnits,
          explicitStatus: cfgStatus ?? existing.explicitStatus,
          tags: existing.tags,
          language: existing.language,
          publicationYear: existing.publicationYear,
          synopsis: existing.synopsis,
          coverUrl: existing.coverUrl ?? coverDataUri,
          finishedDate: existing.finishedDate,
          quotes: [...existing.quotes, ...cfgQuotes],
          stats: statsMap[existing.externalId] ??
              statsMap[hash] ??
              statsMap[normalizeKey(existing.title)] ??
              existing.stats,
          source: existing.source,
        );
      } else {
        final meta = cfg['metadata'] is Map<String, dynamic>
            ? cfg['metadata'] as Map<String, dynamic>
            : cfg;
        final title = _firstNonEmpty([
          meta['title']?.toString(),
          cfg['title']?.toString(),
        ]);
        if (title.isNotEmpty) {
          booksByKey[key] = ParsedReadestBook(
            externalId: key,
            title: title,
            author: _firstNonEmpty([
              _flattenYamlValue(meta['author']),
              _flattenYamlValue(meta['authors']),
              'Unknown author',
            ]),
            progressFraction: cfgProgress,
            explicitStatus: cfgStatus,
            coverUrl: coverDataUri,
            quotes: cfgQuotes,
            stats: statsMap[hash] ?? statsMap[normalizeKey(title)],
            source: 'Readest Backup',
          );
        }
      }
    });

    // Attach book-level stats when available.
    final mergedBooks = booksByKey.values.map((b) {
      final rawId = b.externalId.replaceFirst('readest_', '');
      final matched = b.stats ??
          statsMap[b.externalId] ??
          statsMap[rawId] ??
          statsMap[normalizeKey(b.title)];
      if (matched == null) return b;
      return ParsedReadestBook(
        externalId: b.externalId,
        title: b.title,
        author: b.author,
        isbn: b.isbn,
        format: b.format,
        progressFraction: b.progressFraction,
        totalUnits: b.totalUnits,
        explicitStatus: b.explicitStatus,
        tags: b.tags,
        language: b.language,
        publicationYear: b.publicationYear,
        synopsis: b.synopsis,
        coverUrl: b.coverUrl,
        finishedDate: b.finishedDate,
        quotes: b.quotes,
        stats: matched,
        source: b.source,
      );
    }).toList();

    if (sawSqlite && sessions.isEmpty && statsMap.isEmpty) {
      notices.add(
        'Backup includes a SQLite database (.db/.sqlite3). Library and JSON files were imported; export statistics.json from Readest to include session history.',
      );
    }

    return ReadestParseBundle(
      books: mergedBooks,
      sessions: sessions,
      bookStats: statsMap,
      notices: notices,
    );
  }

  /// Parses Readest's `library.json` (array of books or `{books: [...]}`).
  static ReadestParseBundle parseReadestLibraryJson(String rawJson) {
    final books = <ParsedReadestBook>[];
    try {
      final decoded = jsonDecode(rawJson);
      final List<dynamic> items;
      if (decoded is List) {
        items = decoded;
      } else if (decoded is Map<String, dynamic>) {
        if (decoded['books'] is List) {
          items = decoded['books'] as List;
        } else if (decoded['library'] is List) {
          items = decoded['library'] as List;
        } else {
          items = const [];
        }
      } else {
        items = const [];
      }

      for (final raw in items) {
        if (raw is! Map<String, dynamic>) continue;
        final meta = raw['metadata'] is Map<String, dynamic>
            ? raw['metadata'] as Map<String, dynamic>
            : raw;
        final title = _firstNonEmpty([
          raw['title']?.toString(),
          meta['title']?.toString(),
        ]);
        if (title.isEmpty) continue;

        final author = _firstNonEmpty([
          _flattenYamlValue(raw['author']),
          _flattenYamlValue(raw['authors']),
          _flattenYamlValue(meta['author']),
          _flattenYamlValue(meta['authors']),
          'Unknown author',
        ]);

        final hash = _firstNonEmpty([
          raw['bookMd5']?.toString(),
          raw['hash']?.toString(),
          raw['id']?.toString(),
          normalizeKey(title).replaceAll(' ', '_'),
        ]);
        final isbn = _firstNonEmpty([
          raw['isbn']?.toString(),
          meta['isbn']?.toString(),
          meta['identifier']?.toString(),
        ]).replaceAll(RegExp(r'[^0-9Xx]'), '');

        double progress = _parseProgressFraction(
          raw['progress'] ?? raw['readingProgress'] ?? raw['percentage'],
        );
        final pageCount = _parsePositiveInt(
              raw['totalPages'] ??
                  raw['pageCount'] ??
                  raw['pages'] ??
                  meta['pageCount'] ??
                  meta['pages'],
            ) ??
            300;
        if (progress == 0 && raw['progress'] is List) {
          final pList = raw['progress'] as List;
          if (pList.length >= 2) {
            final cur = (pList[0] as num?)?.toDouble() ?? 0;
            final tot = (pList[1] as num?)?.toDouble() ?? 0;
            if (tot > 0) progress = (cur / tot).clamp(0.0, 1.0);
          }
        }

        final status = _parseStatus(
          (raw['readingStatus'] ?? raw['status'] ?? '').toString(),
        );
        final format = _parseFormat(
          (raw['format'] ?? raw['ext'] ?? 'epub').toString(),
        );
        final tags = _parseStringList(raw['tags'] ?? meta['subject']);
        final lang = _firstNonEmpty([
          raw['primaryLanguage']?.toString(),
          meta['language']?.toString(),
        ]);
        final pubYear = _parseYear(meta['published'] ?? raw['published']) ??
            DateTime.now().year;
        final desc = _firstNonEmpty([
          meta['description']?.toString(),
          raw['description']?.toString(),
          raw['synopsis']?.toString(),
          meta['summary']?.toString(),
        ]);
        final cover = _firstNonEmpty([
          raw['coverUrl']?.toString(),
          raw['coverImageUrl']?.toString(),
          meta['cover']?.toString(),
        ]);
        final coverUrl =
            cover.startsWith('http://') || cover.startsWith('https://')
                ? cover
                : null;
        final updatedAt = _parseDate(
          raw['finishedAt'] ?? raw['updatedAt'] ?? raw['lastReadAt'],
        );
        final quotes = _extractJsonAnnotations(raw);

        books.add(
          ParsedReadestBook(
            externalId: 'readest_$hash',
            title: title,
            author: author,
            isbn: isbn.length >= 10 ? isbn : '',
            format: format,
            progressFraction: progress,
            totalUnits: pageCount,
            explicitStatus: status,
            tags: tags,
            language:
                lang.length >= 2 ? lang.substring(0, 2).toLowerCase() : '',
            publicationYear: pubYear,
            synopsis: desc,
            coverUrl: coverUrl,
            finishedDate: status == ShelfStatus.finished ? updatedAt : null,
            quotes: quotes,
            source: 'Readest Backup',
          ),
        );
      }
      return ReadestParseBundle(books: books);
    } catch (e) {
      return ReadestParseBundle(
        notices: ['Could not parse Readest library JSON: $e'],
      );
    }
  }

  /// Parses Readest's `statistics.json`, supporting BOTH:
  /// 1. Real Readest export: `{"books": [{bookMd5, title, authors}], "events": [{bookMd5, page, startTime, duration, totalPages}]}`
  /// 2. Session/summary format: `{"sessions": [...], "bookStatistics": {...}}`
  static ReadestParseBundle parseReadestStatisticsJson(String rawJson) {
    final sessions = <ParsedReadestSession>[];
    final bookStats = <String, ReadestBookStats>{};
    final parsedBooks = <ParsedReadestBook>[];

    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        return const ReadestParseBundle(
          notices: ['Statistics JSON must be an object.'],
        );
      }

      // Path A: Real Readest export with `books` + raw page-turn `events`.
      if (decoded['events'] is List) {
        final rawBooks = decoded['books'] as List? ?? const [];
        final metaByMd5 = <String, ({String title, String authors})>{};
        for (final item in rawBooks) {
          if (item is! Map<String, dynamic>) continue;
          final md5 = _firstNonEmpty([
            item['bookMd5']?.toString(),
            item['hash']?.toString(),
            item['bookId']?.toString(),
          ]);
          final title = _firstNonEmpty([item['title']?.toString()]);
          final authors = _firstNonEmpty([
            _flattenYamlValue(item['authors']),
            _flattenYamlValue(item['author']),
          ]);
          if (md5.isNotEmpty && title.isNotEmpty) {
            metaByMd5[md5] = (title: title, authors: authors);
          }
        }

        // Aggregate events by (bookMd5, calendarDay) so 20k page-turns become clean sessions.
        final dayBuckets = <String, _DayBucket>{};
        final bookTotals = <String, _BookAgg>{};
        final events = decoded['events'] as List;

        for (final ev in events) {
          if (ev is! Map<String, dynamic>) continue;
          final md5 = _firstNonEmpty([
            ev['bookMd5']?.toString(),
            ev['hash']?.toString(),
            ev['bookId']?.toString(),
          ]);
          if (md5.isEmpty) continue;
          final startRaw = ev['startTime'] ?? ev['timestamp'] ?? ev['date'];
          final date = _parseDate(startRaw);
          if (date == null) continue;
          final local = date.toLocal();
          final dayKey =
              '$md5::${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';

          final durSec = ((ev['duration'] as num?)?.toInt() ?? 0).clamp(0, 3600);
          final page = (ev['page'] as num?)?.toInt() ?? 0;
          final totalPages = (ev['totalPages'] as num?)?.toInt() ?? 0;

          final bucket = dayBuckets.putIfAbsent(
            dayKey,
            () => _DayBucket(
              bookMd5: md5,
              day: DateTime(local.year, local.month, local.day),
            ),
          );
          bucket.seconds += durSec;
          if (page > 0) bucket.pages.add(page);

          final agg = bookTotals.putIfAbsent(md5, () => _BookAgg());
          agg.seconds += durSec;
          if (page > 0) agg.pages.add(page);
          if (page > agg.maxPage) agg.maxPage = page;
          if (totalPages > agg.maxTotalPages) agg.maxTotalPages = totalPages;
          agg.days.add(DateTime(local.year, local.month, local.day));
          if (agg.lastReadAt == null || local.isAfter(agg.lastReadAt!)) {
            agg.lastReadAt = local;
          }
        }

        dayBuckets.forEach((_, b) {
          final mins = (b.seconds / 60).round();
          if (mins <= 0 && b.pages.isEmpty) return;
          final meta = metaByMd5[b.bookMd5];
          sessions.add(
            ParsedReadestSession(
              externalBookId: 'readest_${b.bookMd5}',
              bookTitle: meta?.title ?? '',
              date: b.day,
              minutesSpent: mins.clamp(1, 720),
              pagesRead: b.pages.length.clamp(0, 2000),
            ),
          );
        });

        bookTotals.forEach((md5, agg) {
          final meta = metaByMd5[md5];
          final stat = ReadestBookStats(
            totalMinutes: (agg.seconds / 60).round(),
            totalPages: agg.pages.length,
            sessionsCount: agg.days.length,
            lastReadAt: agg.lastReadAt,
          );
          bookStats['readest_$md5'] = stat;
          bookStats[md5] = stat;
          if (meta != null && meta.title.isNotEmpty) {
            bookStats[normalizeKey(meta.title)] = stat;
          }

          // Skip scratch PDFs with empty authors (e.g. "DEPLOY_STEPS") when creating new library entries.
          if (meta != null &&
              meta.title.isNotEmpty &&
              meta.authors.isNotEmpty) {
            final totalUnits = agg.maxTotalPages > 0 ? agg.maxTotalPages : 300;
            final progress = agg.maxTotalPages > 0
                ? (agg.maxPage / agg.maxTotalPages).clamp(0.0, 1.0)
                : 0.0;
            parsedBooks.add(
              ParsedReadestBook(
                externalId: 'readest_$md5',
                title: meta.title,
                author: meta.authors,
                format: BookFormat.ebook,
                progressFraction: progress,
                totalUnits: totalUnits,
                stats: stat,
                source: 'Readest Statistics',
              ),
            );
          }
        });

        return ReadestParseBundle(
          books: parsedBooks,
          sessions: sessions,
          bookStats: bookStats,
        );
      }

      // Path B: Session / summary JSON format.
      final rawSessions = decoded['sessions'] ?? decoded['readingSessions'];
      if (rawSessions is List) {
        for (final item in rawSessions) {
          if (item is! Map<String, dynamic>) continue;
          final date = _parseDate(
                item['date'] ??
                    item['startTime'] ??
                    item['startedAt'] ??
                    item['timestamp'],
              ) ??
              DateTime.now();
          final mins = _parseDurationMinutes(item);
          final pages = _parsePositiveInt(
                item['pagesRead'] ?? item['pages'] ?? item['pagesDelta'],
              ) ??
              0;
          if (mins <= 0 && pages <= 0) continue;
          final bId = _firstNonEmpty([
            item['bookMd5']?.toString(),
            item['bookHash']?.toString(),
            item['bookId']?.toString(),
            item['hash']?.toString(),
          ]);
          final bTitle = _firstNonEmpty([
            item['bookTitle']?.toString(),
            item['title']?.toString(),
          ]);
          sessions.add(
            ParsedReadestSession(
              externalBookId: bId.isNotEmpty ? 'readest_$bId' : '',
              bookTitle: bTitle,
              date: date,
              minutesSpent: mins.clamp(1, 720),
              pagesRead: pages.clamp(0, 2000),
            ),
          );
        }
      }

      final rawBooks = decoded['bookStatistics'] ?? decoded['books'];
      if (rawBooks is Map<String, dynamic>) {
        rawBooks.forEach((key, val) {
          if (val is! Map<String, dynamic>) return;
          bookStats['readest_$key'] = ReadestBookStats(
            totalMinutes: _parseDurationMinutes(val),
            totalPages: _parsePositiveInt(
                  val['totalPages'] ?? val['pagesRead'] ?? val['pages'],
                ) ??
                0,
            sessionsCount: _parsePositiveInt(
                  val['sessionsCount'] ?? val['sessionCount'] ?? val['sessions'],
                ) ??
                0,
            lastReadAt: _parseDate(val['lastReadAt'] ?? val['updatedAt']),
          );
        });
      }

      // Roll up sessions into per-book stats if no explicit aggregate map existed.
      if (bookStats.isEmpty && sessions.isNotEmpty) {
        final byKey = <String, List<ParsedReadestSession>>{};
        for (final s in sessions) {
          final k = s.externalBookId.isNotEmpty
              ? s.externalBookId
              : normalizeKey(s.bookTitle);
          if (k.isEmpty) continue;
          byKey.putIfAbsent(k, () => []).add(s);
        }
        byKey.forEach((k, list) {
          final mins = list.fold<int>(0, (acc, s) => acc + s.minutesSpent);
          final pages = list.fold<int>(0, (acc, s) => acc + s.pagesRead);
          list.sort((a, b) => b.date.compareTo(a.date));
          bookStats[k] = ReadestBookStats(
            totalMinutes: mins,
            totalPages: pages,
            sessionsCount: list.length,
            lastReadAt: list.first.date,
          );
        });
      }

      return ReadestParseBundle(
        books: parsedBooks,
        sessions: sessions,
        bookStats: bookStats,
      );
    } catch (e) {
      return ReadestParseBundle(
        notices: ['Could not parse Readest statistics JSON: $e'],
      );
    }
  }

  static List<ParsedReadestQuote> _extractJsonAnnotations(
    Map<String, dynamic> container,
  ) {
    final quotes = <ParsedReadestQuote>[];
    final rawList = container['booknotes'] ??
        container['annotations'] ??
        container['highlights'];
    if (rawList is! List) return quotes;

    for (final item in rawList) {
      if (item is! Map<String, dynamic>) continue;
      final text = _firstNonEmpty([
        item['text']?.toString(),
        item['quote']?.toString(),
        item['content']?.toString(),
      ]);
      if (text.isEmpty) continue;
      final note = _firstNonEmpty([
        item['note']?.toString(),
        item['comment']?.toString(),
      ]);
      final chapter = _firstNonEmpty([
        item['chapter']?.toString(),
        item['chapterTitle']?.toString(),
      ]);
      final page = item['page']?.toString();
      final loc = chapter.isNotEmpty
          ? chapter
          : (page != null && page.isNotEmpty ? 'p. $page' : 'Readest highlight');
      quotes.add(
        ParsedReadestQuote(
          text: text,
          personalNote: note,
          locationLabel: loc,
          tags: const ['Readest', 'Highlight'],
          createdAt: _parseDate(item['createdAt'] ?? item['updatedAt']),
        ),
      );
    }
    return quotes;
  }

  static List<ParsedReadestQuote> _extractMarkdownQuotes(String body) {
    final quotes = <ParsedReadestQuote>[];
    final lines = body.split('\n');
    String currentChapter = 'Obsidian note';
    final buffer = <String>[];
    final noteBuffer = <String>[];
    DateTime? currentDate;

    void flush() {
      final rawQuote = _cleanQuoteText(buffer.join(' '));
      final rawNote = _cleanQuoteText(noteBuffer.join(' '));
      if (rawQuote.length >= 4) {
        quotes.add(
          ParsedReadestQuote(
            text: rawQuote,
            personalNote: rawNote,
            locationLabel: currentChapter,
            tags: const ['Readest', 'Obsidian'],
            createdAt: currentDate,
          ),
        );
      }
      buffer.clear();
      noteBuffer.clear();
      currentDate = null;
    }

    final linkPattern = RegExp(
      r'\[[^\]]*\]\((?:https?://web\.readest\.com/[^)]+|readest://[^)]+)\)',
      caseSensitive: false,
    );
    final bareUrlPattern = RegExp(
      r'(?:https?://web\.readest\.com/\S+|readest://\S+)',
      caseSensitive: false,
    );
    final datePattern = RegExp(r'\b(20\d{2}-\d{2}-\d{2})\b');

    for (final rawLine in lines) {
      final line = rawLine.trim();
      if (line.startsWith('<!--') && line.endsWith('-->')) continue;

      if (line.startsWith('##')) {
        flush();
        final heading = line.replaceAll(RegExp(r'^#+\s*'), '').trim();
        if (heading.isNotEmpty &&
            !heading.toLowerCase().contains('my personal notes')) {
          currentChapter = heading;
        }
        continue;
      }

      if (line.startsWith('>')) {
        var stripped = line.substring(1).trim();
        // Skip Obsidian callout headers like `[!quote|yellow]`
        if (stripped.startsWith('[!')) {
          flush();
          final closeIdx = stripped.indexOf(']');
          if (closeIdx != -1) {
            final header = stripped.substring(0, closeIdx + 1).toLowerCase();
            final rest = stripped.substring(closeIdx + 1).trim();
            if (rest.isNotEmpty && !header.contains('book details')) {
              final cleanedRest = _cleanAttributionFromLine(
                rest,
                linkPattern,
                bareUrlPattern,
                datePattern,
                (d) => currentDate ??= d,
              );
              if (cleanedRest.isNotEmpty) buffer.add(cleanedRest);
            }
          }
          continue;
        }

        if (stripped.startsWith('Note:') || stripped.startsWith('**Note:**')) {
          noteBuffer.add(
            stripped.replaceFirst(RegExp(r'^(\*\*Note:\*\*|Note:)\s*'), ''),
          );
          continue;
        }

        // Capture date before stripping attribution link line.
        final dateMatch = datePattern.firstMatch(stripped);
        if (dateMatch != null &&
            (stripped.contains('web.readest.com') ||
                stripped.contains('readest://') ||
                stripped.startsWith('Added on '))) {
          currentDate ??= DateTime.tryParse(dateMatch.group(1)!);
        }

        final cleaned = _cleanAttributionFromLine(
          stripped,
          linkPattern,
          bareUrlPattern,
          datePattern,
          (d) => currentDate ??= d,
        );

        if (cleaned.isNotEmpty &&
            !stripped.startsWith('Added on ') &&
            !stripped.startsWith('[[readest')) {
          buffer.add(cleaned);
        }
      } else if (line.isEmpty && buffer.isNotEmpty) {
        flush();
      }
    }
    flush();
    return quotes;
  }

  /// Removes Readest annotation deep links, dates attached to them, and block IDs.
  static String _cleanAttributionFromLine(
    String line,
    RegExp linkPattern,
    RegExp bareUrlPattern,
    RegExp datePattern,
    void Function(DateTime) onDate,
  ) {
    final hasReadestLink =
        linkPattern.hasMatch(line) || bareUrlPattern.hasMatch(line);
    var out = line
        .replaceAll(linkPattern, '')
        .replaceAll(bareUrlPattern, '')
        .replaceAll(RegExp(r'\s*\^[a-zA-Z0-9-]+$'), '')
        .trim();

    if (hasReadestLink) {
      final dm = datePattern.firstMatch(out);
      if (dm != null) {
        final parsed = DateTime.tryParse(dm.group(1)!);
        if (parsed != null) onDate(parsed);
        out = out.replaceFirst(
          RegExp(r'^[\s·•|—–-]*20\d{2}-\d{2}-\d{2}[\s·•|—–-]*'),
          '',
        );
      }
      out = out.replaceFirst(RegExp(r'^[\s·•|—–-]+'), '').trim();
    }
    return out;
  }

  static String _cleanQuoteText(String raw) {
    return raw
        .replaceAll(RegExp(r'\s*\^[a-zA-Z0-9-]+$'), '')
        .replaceAll(
          RegExp(
            r'\[[^\]]*\]\((?:https?://web\.readest\.com/[^)]+|readest://[^)]+)\)',
            caseSensitive: false,
          ),
          '',
        )
        .replaceFirst(
          RegExp(r'^[\s·•|—–-]*20\d{2}-\d{2}-\d{2}[\s·•|—–-]*'),
          '',
        )
        .replaceFirst(RegExp(r'^[\s·•|—–-]+'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static Map<String, dynamic> _parseSimpleYaml(String yaml) {
    final map = <String, dynamic>{};
    final lines = yaml.split('\n');
    String? activeListKey;

    for (final raw in lines) {
      final trimmed = raw.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;

      if (trimmed.startsWith('- ') && activeListKey != null) {
        final item = _stripQuotes(trimmed.substring(2).trim());
        final list = (map[activeListKey] as List<String>?) ?? <String>[];
        list.add(item);
        map[activeListKey] = list;
        continue;
      }

      final colon = raw.indexOf(':');
      if (colon == -1) continue;
      final key = raw.substring(0, colon).trim();
      final val = raw.substring(colon + 1).trim();

      if (val.isEmpty) {
        activeListKey = key;
        map[key] = <String>[];
      } else if (val.startsWith('[') && val.endsWith(']')) {
        activeListKey = null;
        final inner = val.substring(1, val.length - 1).trim();
        map[key] = inner.isEmpty
            ? <String>[]
            : inner.split(',').map((s) => _stripQuotes(s.trim())).toList();
      } else {
        activeListKey = null;
        map[key] = _stripQuotes(val);
      }
    }
    return map;
  }

  static String _stripQuotes(String s) {
    if (s.length >= 2 &&
        ((s.startsWith('"') && s.endsWith('"')) ||
            (s.startsWith("'") && s.endsWith("'")))) {
      return s.substring(1, s.length - 1);
    }
    return s;
  }

  static String _extractH1(String body) {
    for (final line in body.split('\n')) {
      final t = line.trim();
      if (t.startsWith('# ')) return t.substring(2).trim();
    }
    return '';
  }

  static String _flattenYamlValue(dynamic val) {
    if (val == null) return '';
    if (val is List) {
      return val
          .map((e) => e.toString().trim())
          .where((s) => s.isNotEmpty)
          .join(', ');
    }
    return val.toString().trim();
  }

  static List<String> _parseStringList(dynamic val) {
    if (val == null) return const [];
    if (val is List) {
      return val
          .map((e) => e.toString().trim().replaceFirst(RegExp(r'^#'), ''))
          .where((s) => s.isNotEmpty)
          .toList();
    }
    final str = val.toString().trim();
    if (str.isEmpty) return const [];
    return str
        .split(',')
        .map((s) => s.trim().replaceFirst(RegExp(r'^#'), ''))
        .where((s) => s.isNotEmpty)
        .toList();
  }

  static double _parseProgressFraction(dynamic raw) {
    if (raw == null) return 0;
    if (raw is num) {
      final d = raw.toDouble();
      if (d <= 0) return 0;
      if (d <= 1.0) return d;
      return (d / 100.0).clamp(0.0, 1.0);
    }
    final cleaned = raw.toString().replaceAll('%', '').trim();
    final parsed = double.tryParse(cleaned);
    if (parsed == null || parsed <= 0) return 0;
    if (raw.toString().contains('%') || parsed > 1.0) {
      return (parsed / 100.0).clamp(0.0, 1.0);
    }
    return parsed.clamp(0.0, 1.0);
  }

  static ShelfStatus? _parseStatus(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower.isEmpty) return null;
    if (lower == 'finished' ||
        lower == 'complete' ||
        lower == 'completed' ||
        lower == 'read') {
      return ShelfStatus.finished;
    }
    if (lower == 'reading' ||
        lower == 'in-progress' ||
        lower == 'currently-reading') {
      return ShelfStatus.reading;
    }
    if (lower == 'dnf' || lower == 'abandoned' || lower == 'dropped') {
      return ShelfStatus.dnf;
    }
    if (lower == 'tbr' || lower == 'unread' || lower == 'want-to-read') {
      return ShelfStatus.tbr;
    }
    return null;
  }

  static BookFormat _parseFormat(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('cbz') ||
        lower.contains('cbr') ||
        lower.contains('comic') ||
        lower.contains('manga')) {
      return BookFormat.comic;
    }
    if (lower.contains('audio') ||
        lower.contains('m4b') ||
        lower.contains('mp3')) {
      return BookFormat.audiobook;
    }
    if (lower.contains('physical') || lower.contains('print')) {
      return BookFormat.physical;
    }
    return BookFormat.ebook;
  }

  static int? _parsePositiveInt(dynamic raw) {
    if (raw == null) return null;
    if (raw is int) return raw > 0 ? raw : null;
    if (raw is num) return raw.round() > 0 ? raw.round() : null;
    final parsed = int.tryParse(raw.toString().trim());
    return (parsed != null && parsed > 0) ? parsed : null;
  }

  static int _parseDurationMinutes(Map<String, dynamic> map) {
    final mins = map['durationMinutes'] ?? map['minutesSpent'] ?? map['minutes'];
    if (mins is num && mins > 0) return mins.round();
    final secs = map['durationSeconds'] ??
        map['totalTimeSeconds'] ??
        map['duration'] ??
        map['readTime'];
    if (secs is num && secs > 0) {
      if (secs > 3000 ||
          map.containsKey('durationSeconds') ||
          map.containsKey('totalTimeSeconds')) {
        return (secs / 60).round().clamp(1, 100000);
      }
      return secs.round();
    }
    return 0;
  }

  static int? _parseYear(dynamic raw) {
    if (raw == null) return null;
    final match = RegExp(r'(19|20)\d{2}').firstMatch(raw.toString());
    return match != null ? int.tryParse(match.group(0)!) : null;
  }

  static DateTime? _parseDate(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) {
      final n = raw.toInt();
      return DateTime.fromMillisecondsSinceEpoch(
        n > 10000000000 ? n : n * 1000,
      );
    }
    return DateTime.tryParse(raw.toString());
  }

  static String _decodeUtf8(dynamic content) {
    if (content is Uint8List) return utf8.decode(content, allowMalformed: true);
    if (content is List<int>) return utf8.decode(content, allowMalformed: true);
    return content.toString();
  }

  static String _parentDir(String path) {
    final norm = path.replaceAll('\\', '/');
    final idx = norm.lastIndexOf('/');
    return idx == -1 ? '' : norm.substring(0, idx);
  }

  static String _folderLeaf(String dir) {
    final norm = dir.replaceAll('\\', '/');
    final idx = norm.lastIndexOf('/');
    return idx == -1 ? norm : norm.substring(idx + 1);
  }

  static String _firstNonEmpty(List<String?> candidates) {
    for (final c in candidates) {
      if (c != null && c.trim().isNotEmpty) return c.trim();
    }
    return '';
  }
}

class _DayBucket {
  _DayBucket({required this.bookMd5, required this.day});
  final String bookMd5;
  final DateTime day;
  int seconds = 0;
  final Set<int> pages = {};
}

class _BookAgg {
  int seconds = 0;
  final Set<int> pages = {};
  final Set<DateTime> days = {};
  int maxPage = 0;
  int maxTotalPages = 0;
  DateTime? lastReadAt;
}
