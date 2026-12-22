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
/// `library.json`, per-book `config.json`, and `statistics.json`.
class ReadestImportService {
  static String normalizeKey(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\u0980-\u09ff\u3040-\u30ff\u4e00-\u9faf]+'), ' ').trim();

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
  /// Handles both YAML frontmatter and callout/blockquote highlight blocks.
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
      frontmatter['book_hash']?.toString(),
      frontmatter['hash']?.toString(),
      frontmatter['id']?.toString(),
    ]);
    final externalId = rawId.isNotEmpty
        ? 'readest_$rawId'
        : 'readest_md_${normalizeKey(title).replaceAll(' ', '_')}';

    final isbn = _firstNonEmpty([frontmatter['isbn']?.toString()]);
    final cover = _firstNonEmpty([frontmatter['cover']?.toString()]);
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
          progressFraction:
              cfgProgress > existing.progressFraction ? cfgProgress : existing.progressFraction,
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
          _flattenYamlValue(meta['author']),
          _flattenYamlValue(raw['authors']),
          _flattenYamlValue(meta['authors']),
          'Unknown author',
        ]);

        final hash = _firstNonEmpty([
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
        ]);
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
            language: lang.length >= 2 ? lang.substring(0, 2).toLowerCase() : '',
            publicationYear: pubYear,
            synopsis: desc,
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

  /// Parses Readest's `statistics.json` for sessions and per-book totals.
  static ReadestParseBundle parseReadestStatisticsJson(String rawJson) {
    final sessions = <ParsedReadestSession>[];
    final bookStats = <String, ReadestBookStats>{};
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is Map<String, dynamic>) {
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
            final mins = _parseDurationMinutes(val);
            final pages = _parsePositiveInt(
                  val['totalPages'] ?? val['pagesRead'] ?? val['pages'],
                ) ??
                0;
            final count = _parsePositiveInt(
                  val['sessionsCount'] ?? val['sessionCount'] ?? val['sessions'],
                ) ??
                0;
            final lastRead = _parseDate(val['lastReadAt'] ?? val['updatedAt']);
            bookStats['readest_$key'] = ReadestBookStats(
              totalMinutes: mins,
              totalPages: pages,
              sessionsCount: count,
              lastReadAt: lastRead,
            );
          });
        } else if (rawBooks is List) {
          for (final item in rawBooks) {
            if (item is! Map<String, dynamic>) continue;
            final key = _firstNonEmpty([
              item['bookHash']?.toString(),
              item['bookId']?.toString(),
              item['title']?.toString(),
            ]);
            if (key.isEmpty) continue;
            final stat = ReadestBookStats(
              totalMinutes: _parseDurationMinutes(item),
              totalPages: _parsePositiveInt(
                    item['totalPages'] ?? item['pagesRead'] ?? item['pages'],
                  ) ??
                  0,
              sessionsCount: _parsePositiveInt(
                    item['sessionsCount'] ?? item['sessionCount'],
                  ) ??
                  0,
              lastReadAt: _parseDate(item['lastReadAt'] ?? item['updatedAt']),
            );
            bookStats['readest_$key'] = stat;
            final titleKey = normalizeKey(item['title']?.toString() ?? '');
            if (titleKey.isNotEmpty) {
              bookStats[titleKey] = stat;
            }
          }
        }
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

      return ReadestParseBundle(sessions: sessions, bookStats: bookStats);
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

    void flush() {
      final rawQuote = buffer
          .join(' ')
          .replaceAll(RegExp(r'\s*\^[a-zA-Z0-9-]+$'), '')
          .replaceAll(RegExp(r'\[[^\]]*\]\(readest://[^)]+\)'), '')
          .trim();
      final rawNote = noteBuffer.join(' ').trim();
      if (rawQuote.length >= 4) {
        quotes.add(
          ParsedReadestQuote(
            text: rawQuote,
            personalNote: rawNote,
            locationLabel: currentChapter,
            tags: const ['Readest', 'Obsidian'],
          ),
        );
      }
      buffer.clear();
      noteBuffer.clear();
    }

    for (final rawLine in lines) {
      final line = rawLine.trim();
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
          final closeIdx = stripped.indexOf(']');
          if (closeIdx != -1) {
            final rest = stripped.substring(closeIdx + 1).trim();
            if (rest.isNotEmpty && !stripped.toLowerCase().contains('book details')) {
              buffer.add(rest);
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
        if (stripped.isNotEmpty &&
            !stripped.startsWith('Added on ') &&
            !stripped.startsWith('[[readest')) {
          buffer.add(stripped);
        }
      } else if (line.isEmpty && buffer.isNotEmpty) {
        flush();
      }
    }
    flush();
    return quotes;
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
    if (val is List) return val.map((e) => e.toString().trim()).where((s) => s.isNotEmpty).join(', ');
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
    if (lower == 'finished' || lower == 'complete' || lower == 'completed' || lower == 'read') {
      return ShelfStatus.finished;
    }
    if (lower == 'reading' || lower == 'in-progress' || lower == 'currently-reading') {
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
    if (lower.contains('cbz') || lower.contains('cbr') || lower.contains('comic') || lower.contains('manga')) {
      return BookFormat.comic;
    }
    if (lower.contains('audio') || lower.contains('m4b') || lower.contains('mp3')) {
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
    final secs = map['durationSeconds'] ?? map['totalTimeSeconds'] ?? map['duration'] ?? map['readTime'];
    if (secs is num && secs > 0) {
      // Heuristic: values > 3000 in "duration" are almost always seconds.
      if (secs > 3000 || map.containsKey('durationSeconds') || map.containsKey('totalTimeSeconds')) {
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
    if (raw is int) {
      return DateTime.fromMillisecondsSinceEpoch(raw > 10000000000 ? raw : raw * 1000);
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
