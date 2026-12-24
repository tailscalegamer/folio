import '../models/book.dart';

/// One parsed row from a CSV or TXT ISBN import list.
class BulkIsbnEntry {
  const BulkIsbnEntry({
    required this.isbn,
    this.status,
    this.title = '',
    this.author = '',
    this.collections = const [],
    this.format,
  });

  final String isbn;
  final ShelfStatus? status;
  final String title;
  final String author;
  final List<String> collections;
  final BookFormat? format;
}

class BulkIsbnParseResult {
  const BulkIsbnParseResult({
    this.entries = const [],
    this.skippedCount = 0,
    this.duplicateCount = 0,
  });

  final List<BulkIsbnEntry> entries;
  final int skippedCount;
  final int duplicateCount;
}

class BulkIsbnImportSummary {
  const BulkIsbnImportSummary({
    required this.added,
    required this.updatedExisting,
    required this.notFoundIsbns,
    required this.skipped,
  });

  final int added;
  final int updatedExisting;
  final List<String> notFoundIsbns;
  final int skipped;
}

/// Parses `.csv` or `.txt` files containing ISBNs and optional reading statuses,
/// titles, authors, formats, and collection/shelf names (also compatible with
/// Goodreads CSV exports).
class BulkIsbnImportService {
  static String normalizeIsbn(String raw) {
    final cleaned = raw.toUpperCase().replaceAll(RegExp(r'[^0-9X]'), '');
    if (RegExp(r'^\d{9}[\dX]$').hasMatch(cleaned)) return cleaned;
    if (RegExp(r'^\d{13}$').hasMatch(cleaned)) return cleaned;
    return '';
  }

  static ShelfStatus? parseStatus(String raw) {
    final lower = raw.trim().toLowerCase().replaceAll('_', '-');
    if (lower.isEmpty) return null;
    if (lower == 'read' ||
        lower == 'finished' ||
        lower == 'complete' ||
        lower == 'completed' ||
        lower == 'done') {
      return ShelfStatus.finished;
    }
    if (lower == 'reading' ||
        lower == 'currently-reading' ||
        lower == 'currently reading' ||
        lower == 'in-progress' ||
        lower == 'in progress') {
      return ShelfStatus.reading;
    }
    if (lower == 'tbr' ||
        lower == 'to-read' ||
        lower == 'to read' ||
        lower == 'want-to-read' ||
        lower == 'want to read' ||
        lower == 'unread' ||
        lower == 'wishlist' ||
        lower == 'plan') {
      return ShelfStatus.tbr;
    }
    if (lower == 'dnf' ||
        lower == 'abandoned' ||
        lower == 'dropped' ||
        lower == 'did-not-finish' ||
        lower == 'did not finish' ||
        lower == 'paused') {
      return ShelfStatus.dnf;
    }
    return null;
  }

  static BookFormat? parseFormat(String raw) {
    final lower = raw.trim().toLowerCase();
    if (lower.isEmpty) return null;
    if (lower.contains('audio') || lower.contains('audible')) {
      return BookFormat.audiobook;
    }
    if (lower.contains('ebook') ||
        lower.contains('e-book') ||
        lower.contains('epub') ||
        lower.contains('kindle') ||
        lower.contains('pdf')) {
      return BookFormat.ebook;
    }
    if (lower.contains('comic') ||
        lower.contains('manga') ||
        lower.contains('manhwa') ||
        lower.contains('graphic')) {
      return BookFormat.comic;
    }
    if (lower.contains('physical') ||
        lower.contains('paperback') ||
        lower.contains('hardcover') ||
        lower.contains('print')) {
      return BookFormat.physical;
    }
    return null;
  }

  static BulkIsbnParseResult parseText(String content) {
    // Strip UTF-8 BOM if present.
    final normalized = content.replaceFirst('\uFEFF', '');
    final rawLines = normalized
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !l.startsWith('#'))
        .toList();
    if (rawLines.isEmpty) return const BulkIsbnParseResult();

    final firstCols = _splitCsvRow(rawLines.first);
    final headerMap = _detectHeaderColumns(firstCols);
    final startIdx = headerMap != null ? 1 : 0;

    final entries = <BulkIsbnEntry>[];
    final seenIsbns = <String>{};
    int skipped = 0;
    int duplicates = 0;

    for (var i = startIdx; i < rawLines.length; i++) {
      final line = rawLines[i];
      final cols = _splitCsvRow(line);
      if (cols.isEmpty) continue;

      String isbn = '';
      ShelfStatus? status;
      String title = '';
      String author = '';
      BookFormat? format;
      final collections = <String>[];

      if (headerMap != null) {
        final isbnIdx = headerMap['isbn13'] ?? headerMap['isbn'];
        if (isbnIdx != null && isbnIdx < cols.length) {
          isbn = normalizeIsbn(_unwrapExcelFormula(cols[isbnIdx]));
        }
        // Fallback to ISBN-10 column if ISBN-13 cell was empty.
        if (isbn.isEmpty &&
            headerMap['isbn'] != null &&
            headerMap['isbn']! < cols.length) {
          isbn = normalizeIsbn(_unwrapExcelFormula(cols[headerMap['isbn']!]));
        }
        final statusIdx = headerMap['status'];
        if (statusIdx != null && statusIdx < cols.length) {
          status = parseStatus(cols[statusIdx]);
        }
        final titleIdx = headerMap['title'];
        if (titleIdx != null && titleIdx < cols.length) {
          title = cols[titleIdx].trim();
        }
        final authorIdx = headerMap['author'];
        if (authorIdx != null && authorIdx < cols.length) {
          author = cols[authorIdx].trim();
        }
        final formatIdx = headerMap['format'];
        if (formatIdx != null && formatIdx < cols.length) {
          format = parseFormat(cols[formatIdx]);
        }
        final shelfIdx = headerMap['collection'];
        if (shelfIdx != null && shelfIdx < cols.length) {
          collections.addAll(_parseCollections(cols[shelfIdx]));
        }
      } else {
        // Headerless line: either plain ISBN, "ISBN status", or "ISBN, status[, collection]".
        final effectiveCols = cols.length == 1
            ? line.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList()
            : cols;
        for (final col in effectiveCols) {
          final maybeIsbn = normalizeIsbn(_unwrapExcelFormula(col));
          if (isbn.isEmpty && maybeIsbn.isNotEmpty) {
            isbn = maybeIsbn;
            continue;
          }
          final maybeStatus = parseStatus(col);
          if (status == null && maybeStatus != null) {
            status = maybeStatus;
            continue;
          }
          final maybeFormat = parseFormat(col);
          if (format == null && maybeFormat != null) {
            format = maybeFormat;
            continue;
          }
          final trimmedCol = col.trim();
          if (trimmedCol.isNotEmpty && isbn.isNotEmpty) {
            collections.addAll(_parseCollections(trimmedCol));
          }
        }
      }

      if (isbn.isEmpty) {
        skipped++;
        continue;
      }
      if (!seenIsbns.add(isbn)) {
        duplicates++;
        continue;
      }

      entries.add(
        BulkIsbnEntry(
          isbn: isbn,
          status: status,
          title: title,
          author: author,
          format: format,
          collections: collections,
        ),
      );
    }

    return BulkIsbnParseResult(
      entries: entries,
      skippedCount: skipped,
      duplicateCount: duplicates,
    );
  }

  /// Strips Goodreads' `="978..."` Excel wrapper around ISBN columns.
  static String _unwrapExcelFormula(String raw) {
    final t = raw.trim();
    final match = RegExp(r'^="?(.*?)"?$').firstMatch(t);
    return match != null ? match.group(1) ?? t : t;
  }

  static List<String> _parseCollections(String raw) {
    return raw
        .split(RegExp(r'[|;]'))
        .expand((part) => part.split(','))
        .map((s) => s.trim())
        .where((s) =>
            s.isNotEmpty &&
            parseStatus(s) == null) // Avoid duplicating status as a collection tag.
        .toList();
  }

  static Map<String, int>? _detectHeaderColumns(List<String> cols) {
    final map = <String, int>{};
    for (var i = 0; i < cols.length; i++) {
      final h = cols[i].trim().toLowerCase();
      if (h == 'isbn13' || h == 'isbn-13' || h == 'isbn 13') {
        map['isbn13'] = i;
      } else if (h == 'isbn' || h == 'isbn10' || h == 'isbn-10') {
        map['isbn'] = i;
      } else if (h == 'status' ||
          h == 'reading status' ||
          h == 'reading_status' ||
          h == 'shelf' ||
          h == 'exclusive shelf') {
        map['status'] = i;
      } else if (h == 'title' || h == 'book title' || h == 'name') {
        map['title'] = i;
      } else if (h == 'author' || h == 'authors' || h == 'author l-f') {
        map.putIfAbsent('author', () => i);
      } else if (h == 'collection' ||
          h == 'collections' ||
          h == 'shelves' ||
          h == 'custom shelf' ||
          h == 'bookshelves' ||
          h == 'list' ||
          h == 'lists' ||
          h == 'tags') {
        map['collection'] = i;
      } else if (h == 'format' || h == 'binding' || h == 'media') {
        map['format'] = i;
      }
    }
    return (map.containsKey('isbn') || map.containsKey('isbn13')) ? map : null;
  }

  /// Splits one CSV/TSV/semicolon-separated row while honoring quoted fields.
  static List<String> _splitCsvRow(String row) {
    final trimmed = row.trim();
    if (trimmed.isEmpty) return const [];
    final sep = _detectDelimiter(trimmed);
    if (sep == null) return [trimmed];

    final out = <String>[];
    final buf = StringBuffer();
    bool inQuotes = false;

    for (var i = 0; i < trimmed.length; i++) {
      final ch = trimmed[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < trimmed.length && trimmed[i + 1] == '"') {
          buf.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == sep && !inQuotes) {
        out.add(buf.toString().trim());
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    out.add(buf.toString().trim());
    return out;
  }

  static String? _detectDelimiter(String row) {
    if (row.contains('\t')) return '\t';
    if (row.contains(',')) return ',';
    if (row.contains(';')) return ';';
    return null;
  }
}
