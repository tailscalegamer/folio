import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/seed_data.dart';
import '../models/book.dart';
import '../services/android_native_service.dart';
import '../services/backup_file_service.dart';
import '../services/book_api_service.dart';
import '../services/bulk_isbn_import_service.dart';
import '../services/composite_book_service.dart';
import '../services/google_books_service.dart';
import '../services/readest_import_service.dart';

class BackupImportResult {
  const BackupImportResult({
    required this.success,
    required this.message,
    this.booksCount = 0,
    this.quotesCount = 0,
    this.sessionsCount = 0,
  });

  final bool success;
  final String message;
  final int booksCount;
  final int quotesCount;
  final int sessionsCount;
}

class FolioStore extends ChangeNotifier {
  FolioStore({
    BookMetadataService? metadataService,
    UserProfile? initialProfile,
  }) : _profile = initialProfile ?? const UserProfile() {
    _metadataService = metadataService ??
        CompositeBookService(
          googleBooks: GoogleBooksService(
            apiKeyProvider: () => _googleBooksApiKey,
          ),
        );
  }

  late final BookMetadataService _metadataService;
  String get metadataProviderName => _metadataService.providerName;
  String get coversProviderName => _metadataService.coversProviderName;

  static const _kDarkModeKey = 'folio_dark_mode_v2';
  static const _kGoalKey = 'folio_annual_goal_v2';
  static const _kProfileKey = 'folio_profile_v2';
  static const _kBooksKey = 'folio_books_v2';
  static const _kQuotesKey = 'folio_quotes_v2';
  static const _kReviewsKey = 'folio_reviews_v2';
  static const _kSessionsKey = 'folio_sessions_v2';
  static const _kExcludedWarningsKey = 'folio_excluded_warnings_v2';
  static const _kSocialPreviewKey = 'folio_social_preview_v2';
  static const _kBackupSnapshotKey = 'folio_backup_snapshot_v2';
  static const _kLastBackupAtKey = 'folio_last_backup_at_v2';
  static const _kGoogleBooksApiKey = 'folio_google_books_api_key';
  static const _kPreferredLanguageKey = 'folio_preferred_language_v2';
  static const _kReadestStatsKey = 'folio_readest_stats_v2';
  static const _kObsidianUriKey = 'folio_obsidian_uri_v2';
  static const _kObsidianLabelKey = 'folio_obsidian_label_v2';
  static const _kObsidianLastSyncKey = 'folio_obsidian_last_sync_v2';
  static const _kAutoFinishThresholdKey = 'folio_auto_finish_threshold_v2';
  static const _kKosyncEnabledKey = 'folio_kosync_enabled_v2';
  static const _kKosyncServerUrlKey = 'folio_kosync_server_url_v2';
  static const _kKosyncUsernameKey = 'folio_kosync_username_v2';
  static const _kCustomShelvesKey = 'folio_custom_shelves_v2';
  static int _idSeq = 0;
  static String _nextId(String prefix) =>
      '${prefix}_${DateTime.now().microsecondsSinceEpoch}_${_idSeq++}';

  SharedPreferences? _prefs;
  bool _loaded = false;

  /// Only books the user actually added to their library (persisted locally).
  List<Book> _books = [];
  /// User-defined shelves/collections persisted even when empty.
  List<String> _customShelves = [];
  /// Transient search/ISBN results from external APIs (not persisted until added).
  List<Book> _catalogCache = [];
  List<QuoteNote> _quotes = [];
  List<BookReview> _reviews = [];
  List<ReadingSession> _sessions = [];
  Map<String, ReadestBookStats> _readestStats = {};
  List<FriendActivity> _previewActivity = SeedData.socialPreviewActivity();
  List<BuddyRead> _previewBuddyReads = SeedData.socialPreviewBuddyReads();

  UserProfile _profile;
  bool _darkMode = false;
  int _annualGoal = 12;
  bool _showSocialPreview = false;
  Set<String> _excludedWarnings = {};
  final Set<String> _revealedSpoilers = {};
  DateTime? _lastBackupAt;
  String? _lastBackupPath;
  String _googleBooksApiKey = const String.fromEnvironment('GOOGLE_BOOKS_API_KEY');
  String _preferredLanguage = '';
  String _obsidianFolderUri = '';
  String _obsidianFolderLabel = '';
  DateTime? _lastObsidianSyncAt;
  int _autoFinishThreshold = 95;
  bool _kosyncEnabled = false;
  String _kosyncServerUrl = '';
  String _kosyncUsername = '';

  bool get loaded => _loaded;
  UserProfile get profile => _profile;
  bool get darkMode => _darkMode;
  int get annualGoal => _annualGoal;
  bool get showSocialPreview => _showSocialPreview;
  DateTime? get lastBackupAt => _lastBackupAt;
  String? get lastBackupPath => _lastBackupPath;
  String get googleBooksApiKey => _googleBooksApiKey;
  bool get hasGoogleBooksApiKey => _googleBooksApiKey.trim().isNotEmpty;
  String get preferredLanguage => _preferredLanguage;
  String get obsidianFolderUri => _obsidianFolderUri;
  String get obsidianFolderLabel => _obsidianFolderLabel;
  bool get hasObsidianFolder => _obsidianFolderUri.trim().isNotEmpty;
  DateTime? get lastObsidianSyncAt => _lastObsidianSyncAt;
  int get autoFinishThreshold => _autoFinishThreshold;
  bool get kosyncEnabled => _kosyncEnabled;
  String get kosyncServerUrl => _kosyncServerUrl;
  String get kosyncUsername => _kosyncUsername;
  Map<String, ReadestBookStats> get readestStats => Map.unmodifiable(_readestStats);
  ReadestBookStats? readestStatsForBook(String bookId) => _readestStats[bookId];
  bool get hasBackupSnapshot =>
      (_prefs?.getString(_kBackupSnapshotKey)?.isNotEmpty ?? false);

  List<Book> get libraryBooks => List.unmodifiable(_books);
  List<Book> get allBooks => List.unmodifiable(_books);
  List<QuoteNote> get quotes => List.unmodifiable(_quotes);
  List<BookReview> get reviews => List.unmodifiable(_reviews);
  List<BookReview> get myReviews =>
      _reviews.where((r) => r.isLocalMine).toList(growable: false);
  List<ReadingSession> get sessions => List.unmodifiable(_sessions);
  List<FriendActivity> get activity =>
      _showSocialPreview ? List.unmodifiable(_previewActivity) : const [];
  List<BuddyRead> get buddyReads =>
      _showSocialPreview ? List.unmodifiable(_previewBuddyReads) : const [];
  Set<String> get excludedWarnings => Set.unmodifiable(_excludedWarnings);

  /// Real count of books finished in the current calendar year.
  int get finishedCountThisYear {
    final year = DateTime.now().year;
    return _books
        .where((b) =>
            b.shelf == ShelfStatus.finished &&
            (b.finishedDate == null || b.finishedDate!.year == year))
        .length;
  }

  /// Real count of distinct reading formats finished by the user.
  int get formatsFinishedCount {
    return _books
        .where((b) => b.shelf == ShelfStatus.finished)
        .map((b) => b.format)
        .toSet()
        .length;
  }

  /// Real consecutive reading streak calculated strictly from logged sessions.
  int get streakDays {
    if (_sessions.isEmpty) return 0;
    final activeDays = _sessions
        .map((s) => DateTime(s.date.year, s.date.month, s.date.day))
        .toSet();
    final now = DateTime.now();
    var cursor = DateTime(now.year, now.month, now.day);
    if (!activeDays.contains(cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (!activeDays.contains(cursor)) return 0;
    }
    int count = 0;
    while (activeDays.contains(cursor)) {
      count += 1;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return count;
  }

  /// Last 70 days of real logged reading minutes (oldest → today).
  List<int> get dailyMinutes {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final byDay = <DateTime, int>{};
    for (final s in _sessions) {
      final d = DateTime(s.date.year, s.date.month, s.date.day);
      byDay[d] = (byDay[d] ?? 0) + s.minutesSpent;
    }
    return List<int>.generate(70, (idx) {
      final day = today.subtract(Duration(days: 69 - idx));
      return byDay[day] ?? 0;
    });
  }

  /// 12 months (Jan..Dec) of real pages-equivalent logged in the current year.
  List<double> get monthlyPages {
    final year = DateTime.now().year;
    final totals = List<double>.filled(12, 0.0);
    for (final s in _sessions) {
      if (s.date.year == year) {
        totals[s.date.month - 1] += s.pagesEquivalent;
      }
    }
    return totals;
  }

  List<ReadingChallenge> get challenges => [
        ReadingChallenge(
          id: 'c_goal',
          title: '${DateTime.now().year} Reading Goal',
          subtitle: 'Annual book target across all formats',
          completed: finishedCountThisYear,
          target: _annualGoal,
          accentHex: 0xFF2B5243,
        ),
        ReadingChallenge(
          id: 'c_formats',
          title: 'All-Format Explorer',
          subtitle: 'Finish print, e-book, audio & manga',
          completed: formatsFinishedCount,
          target: 4,
          accentHex: 0xFFC26242,
        ),
      ];

  /// Strictly user-defined collection shelves (excludes imported tags like `readest`).
  List<String> get userDefinedShelves {
    final seen = <String, String>{};
    for (final shelf in _customShelves) {
      final clean = shelf.trim();
      if (clean.isNotEmpty) {
        seen.putIfAbsent(clean.toLowerCase(), () => clean);
      }
    }
    final list = seen.values.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  List<String> get customLists {
    final seen = <String, String>{};
    for (final shelf in _customShelves) {
      final clean = shelf.trim();
      if (clean.isNotEmpty) {
        seen.putIfAbsent(clean.toLowerCase(), () => clean);
      }
    }
    for (final book in _books) {
      for (final shelf in book.customLists) {
        final clean = shelf.trim();
        if (clean.isNotEmpty) {
          seen.putIfAbsent(clean.toLowerCase(), () => clean);
        }
      }
    }
    final list = seen.values.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return list;
  }

  /// Books belonging to a user-defined shelf/collection.
  int bookCountInShelf(String shelfName) {
    final target = shelfName.trim().toLowerCase();
    return _books
        .where((b) => b.customLists.any((s) => s.trim().toLowerCase() == target))
        .length;
  }

  Book? bookById(String id) {
    for (final b in _books) {
      if (b.id == id) return b;
    }
    for (final b in _catalogCache) {
      if (b.id == id) return b;
    }
    return null;
  }

  List<QuoteNote> quotesForBook(String bookId) =>
      _quotes.where((q) => q.bookId == bookId).toList(growable: false);

  List<BookReview> reviewsForBook(String bookId) =>
      _reviews.where((r) => r.bookId == bookId).toList(growable: false);

  bool isSpoilerRevealed(String id) => _revealedSpoilers.contains(id);

  void toggleSpoilerReveal(String id) {
    if (_revealedSpoilers.contains(id)) {
      _revealedSpoilers.remove(id);
    } else {
      _revealedSpoilers.add(id);
    }
    notifyListeners();
  }

  Future<void> loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _prefs = prefs;
      _darkMode = prefs.getBool(_kDarkModeKey) ?? false;
      _annualGoal = prefs.getInt(_kGoalKey) ?? 12;
      _showSocialPreview = prefs.getBool(_kSocialPreviewKey) ?? false;
      _excludedWarnings =
          (prefs.getStringList(_kExcludedWarningsKey) ?? const []).toSet();

      final profileJson = prefs.getString(_kProfileKey);
      if (profileJson != null) {
        _profile =
            UserProfile.fromJson(jsonDecode(profileJson) as Map<String, dynamic>);
      }

      final booksJson = prefs.getString(_kBooksKey);
      if (booksJson != null) {
        final decoded = jsonDecode(booksJson) as List<dynamic>;
        _books = decoded
            .map((e) => Book.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      final quotesJson = prefs.getString(_kQuotesKey);
      if (quotesJson != null) {
        final decoded = jsonDecode(quotesJson) as List<dynamic>;
        _quotes = decoded
            .map((e) => QuoteNote.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      final reviewsJson = prefs.getString(_kReviewsKey);
      if (reviewsJson != null) {
        final decoded = jsonDecode(reviewsJson) as List<dynamic>;
        _reviews = decoded
            .map((e) => BookReview.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      final sessionsJson = prefs.getString(_kSessionsKey);
      if (sessionsJson != null) {
        final decoded = jsonDecode(sessionsJson) as List<dynamic>;
        _sessions = decoded
            .map((e) => ReadingSession.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      final lastBackupStr = prefs.getString(_kLastBackupAtKey);
      if (lastBackupStr != null) {
        _lastBackupAt = DateTime.tryParse(lastBackupStr);
      }
      final savedKey = prefs.getString(_kGoogleBooksApiKey);
      if (savedKey != null && savedKey.isNotEmpty) {
        _googleBooksApiKey = savedKey;
      }
      _preferredLanguage = prefs.getString(_kPreferredLanguageKey) ?? '';
      _obsidianFolderUri = prefs.getString(_kObsidianUriKey) ?? '';
      _obsidianFolderLabel = prefs.getString(_kObsidianLabelKey) ?? '';
      final obsidianSyncStr = prefs.getString(_kObsidianLastSyncKey);
      if (obsidianSyncStr != null) {
        _lastObsidianSyncAt = DateTime.tryParse(obsidianSyncStr);
      }
      _autoFinishThreshold =
          (prefs.getInt(_kAutoFinishThresholdKey) ?? 95).clamp(80, 100);
      _kosyncEnabled = prefs.getBool(_kKosyncEnabledKey) ?? false;
      _kosyncServerUrl = prefs.getString(_kKosyncServerUrlKey) ?? '';
      _kosyncUsername = prefs.getString(_kKosyncUsernameKey) ?? '';

      _customShelves =
          List<String>.from(prefs.getStringList(_kCustomShelvesKey) ?? const []);

      final statsJson = prefs.getString(_kReadestStatsKey);
      if (statsJson != null) {
        final decoded = jsonDecode(statsJson) as Map<String, dynamic>;
        _readestStats = decoded.map(
          (k, v) => MapEntry(
            k,
            ReadestBookStats.fromJson(v as Map<String, dynamic>),
          ),
        );
      }
      _lastBackupPath = await BackupFileService.backupFilePath();
    } catch (_) {
      // Keep clean empty in-memory state if local storage isn't available.
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  /// Builds a reusable, versioned, pretty-printed JSON backup of all user data.
  String exportBackupJson() {
    final payload = {
      'app': 'awraqio',
      'schemaVersion': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': {
        'darkMode': _darkMode,
        'annualGoal': _annualGoal,
        'excludedWarnings': _excludedWarnings.toList(),
        'autoFinishThreshold': _autoFinishThreshold,
      },
      'profile': _profile.toJson(),
      'customShelves': userDefinedShelves,
      'books': _books.map((b) => b.toJson()).toList(),
      'quotes': _quotes.map((q) => q.toJson()).toList(),
      'reviews': _reviews.map((r) => r.toJson()).toList(),
      'sessions': _sessions.map((s) => s.toJson()).toList(),
      'readestStats': _readestStats.map((k, v) => MapEntry(k, v.toJson())),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  void _updateAutoSnapshot() {
    final json = exportBackupJson();
    final now = DateTime.now();
    _lastBackupAt = now;
    _prefs?.setString(_kBackupSnapshotKey, json);
    _prefs?.setString(_kLastBackupAtKey, now.toIso8601String());
    BackupFileService.saveBackupJson(json).then((path) {
      if (path != null) {
        _lastBackupPath = path;
      }
    });
  }

  /// Manually flushes a fresh reusable `folio_backup.json` file and snapshot.
  Future<String?> saveBackupToLocalFile() async {
    final json = exportBackupJson();
    final now = DateTime.now();
    _lastBackupAt = now;
    await _prefs?.setString(_kBackupSnapshotKey, json);
    await _prefs?.setString(_kLastBackupAtKey, now.toIso8601String());
    final path = await BackupFileService.saveBackupJson(json);
    if (path != null) _lastBackupPath = path;
    notifyListeners();
    return path;
  }

  /// Restores from `folio_backup.json` on disk, falling back to the saved
  /// in-app JSON safety snapshot if the file isn't present.
  Future<BackupImportResult> restoreFromLocalBackup({bool merge = false}) async {
    final fromFile = await BackupFileService.readBackupJson();
    final raw = (fromFile != null && fromFile.trim().isNotEmpty)
        ? fromFile
        : _prefs?.getString(_kBackupSnapshotKey);
    if (raw == null || raw.trim().isEmpty) {
      return const BackupImportResult(
        success: false,
        message: 'No local JSON backup found yet.',
      );
    }
    return importBackupJson(raw, merge: merge);
  }

  /// Validates and restores (or merges) a reusable Folio JSON backup string.
  Future<BackupImportResult> importBackupJson(
    String rawJson, {
    bool merge = false,
  }) async {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        return const BackupImportResult(
          success: false,
          message: 'Backup must be a JSON object.',
        );
      }

      final incomingBooks = (decoded['books'] as List? ?? const [])
          .map((e) => Book.fromJson(e as Map<String, dynamic>))
          .toList();
      final incomingQuotes = (decoded['quotes'] as List? ?? const [])
          .map((e) => QuoteNote.fromJson(e as Map<String, dynamic>))
          .toList();
      final incomingReviews = (decoded['reviews'] as List? ?? const [])
          .map((e) => BookReview.fromJson(e as Map<String, dynamic>))
          .toList();
      final incomingSessions = (decoded['sessions'] as List? ?? const [])
          .map((e) => ReadingSession.fromJson(e as Map<String, dynamic>))
          .toList();

      if (merge) {
        final bookMap = {for (final b in _books) b.id: b};
        for (final b in incomingBooks) {
          bookMap[b.id] = b;
        }
        _books = bookMap.values.toList();

        final quoteMap = {for (final q in _quotes) q.id: q};
        for (final q in incomingQuotes) {
          quoteMap[q.id] = q;
        }
        _quotes = quoteMap.values.toList();

        final reviewMap = {for (final r in _reviews) r.id: r};
        for (final r in incomingReviews) {
          reviewMap[r.id] = r;
        }
        _reviews = reviewMap.values.toList();

        final sessionMap = {for (final s in _sessions) s.id: s};
        for (final s in incomingSessions) {
          sessionMap[s.id] = s;
        }
        _sessions = sessionMap.values.toList();

        if (decoded['readestStats'] is Map<String, dynamic>) {
          final incoming = decoded['readestStats'] as Map<String, dynamic>;
          incoming.forEach((k, v) {
            if (v is Map<String, dynamic>) {
              _readestStats[k] = ReadestBookStats.fromJson(v);
            }
          });
        }
        if (decoded['customShelves'] is List) {
          final existingLower = _customShelves.map((e) => e.toLowerCase()).toSet();
          for (final s in (decoded['customShelves'] as List)) {
            final clean = s.toString().trim();
            if (clean.isNotEmpty && existingLower.add(clean.toLowerCase())) {
              _customShelves.add(clean);
            }
          }
        }
      } else {
        _books = incomingBooks;
        _quotes = incomingQuotes;
        _reviews = incomingReviews;
        _sessions = incomingSessions;
        _readestStats = {};
        _customShelves = decoded['customShelves'] is List
            ? (decoded['customShelves'] as List)
                .map((e) => e.toString().trim())
                .where((s) => s.isNotEmpty)
                .toList()
            : [];
        if (decoded['readestStats'] is Map<String, dynamic>) {
          final incoming = decoded['readestStats'] as Map<String, dynamic>;
          incoming.forEach((k, v) {
            if (v is Map<String, dynamic>) {
              _readestStats[k] = ReadestBookStats.fromJson(v);
            }
          });
        }

        if (decoded['profile'] is Map<String, dynamic>) {
          _profile =
              UserProfile.fromJson(decoded['profile'] as Map<String, dynamic>);
        }
        if (decoded['settings'] is Map<String, dynamic>) {
          final settings = decoded['settings'] as Map<String, dynamic>;
          _darkMode = (settings['darkMode'] as bool?) ?? _darkMode;
          _annualGoal =
              ((settings['annualGoal'] as int?) ?? _annualGoal).clamp(1, 365);
          _excludedWarnings =
              List<String>.from(settings['excludedWarnings'] as List? ?? const [])
                  .toSet();
          _autoFinishThreshold =
              ((settings['autoFinishThreshold'] as int?) ?? _autoFinishThreshold)
                  .clamp(80, 100);
        }
      }

      _saveBooks(updateSnapshot: false);
      _saveQuotes(updateSnapshot: false);
      _saveReviews(updateSnapshot: false);
      _saveSessions(updateSnapshot: false);
      _saveReadestStats(updateSnapshot: false);
      _saveCustomShelves(updateSnapshot: false);
      _saveProfile(updateSnapshot: false);
      _prefs?.setBool(_kDarkModeKey, _darkMode);
      _prefs?.setInt(_kGoalKey, _annualGoal);
      _prefs?.setInt(_kAutoFinishThresholdKey, _autoFinishThreshold);
      _prefs?.setStringList(_kExcludedWarningsKey, _excludedWarnings.toList());
      await saveBackupToLocalFile();

      return BackupImportResult(
        success: true,
        message:
            '${merge ? 'Merged' : 'Restored'} ${incomingBooks.length} books, ${incomingQuotes.length} quotes, and ${incomingSessions.length} sessions.',
        booksCount: incomingBooks.length,
        quotesCount: incomingQuotes.length,
        sessionsCount: incomingSessions.length,
      );
    } catch (e) {
      return BackupImportResult(
        success: false,
        message: 'Could not parse backup JSON: $e',
      );
    }
  }

  void _saveBooks({bool updateSnapshot = true}) {
    _prefs?.setString(
      _kBooksKey,
      jsonEncode(_books.map((b) => b.toJson()).toList()),
    );
    if (updateSnapshot) _updateAutoSnapshot();
  }

  void _saveQuotes({bool updateSnapshot = true}) {
    _prefs?.setString(
      _kQuotesKey,
      jsonEncode(_quotes.map((q) => q.toJson()).toList()),
    );
    if (updateSnapshot) _updateAutoSnapshot();
  }

  void _saveReviews({bool updateSnapshot = true}) {
    _prefs?.setString(
      _kReviewsKey,
      jsonEncode(_reviews.map((r) => r.toJson()).toList()),
    );
    if (updateSnapshot) _updateAutoSnapshot();
  }

  void _saveSessions({bool updateSnapshot = true}) {
    _prefs?.setString(
      _kSessionsKey,
      jsonEncode(_sessions.map((s) => s.toJson()).toList()),
    );
    if (updateSnapshot) _updateAutoSnapshot();
  }

  void _saveReadestStats({bool updateSnapshot = true}) {
    _prefs?.setString(
      _kReadestStatsKey,
      jsonEncode(_readestStats.map((k, v) => MapEntry(k, v.toJson()))),
    );
    if (updateSnapshot) _updateAutoSnapshot();
  }

  void _saveCustomShelves({bool updateSnapshot = true}) {
    _prefs?.setStringList(_kCustomShelvesKey, _customShelves);
    if (updateSnapshot) _updateAutoSnapshot();
  }

  /// Creates a user-defined collection shelf (no-op if blank or duplicate).
  String? createShelf(String name) {
    final clean = name.trim();
    if (clean.isEmpty) return null;
    final lower = clean.toLowerCase();
    for (final existing in customLists) {
      if (existing.toLowerCase() == lower) return existing;
    }
    _customShelves = [..._customShelves, clean];
    _saveCustomShelves();
    notifyListeners();
    return clean;
  }

  /// Renames a user-defined collection shelf across all books carrying it.
  bool renameShelf(String oldName, String newName) {
    final oldTrim = oldName.trim();
    final newTrim = newName.trim();
    if (oldTrim.isEmpty || newTrim.isEmpty) return false;
    final oldLower = oldTrim.toLowerCase();
    final newLower = newTrim.toLowerCase();

    bool existsElsewhere = false;
    for (final s in customLists) {
      final sl = s.toLowerCase();
      if (sl == newLower && sl != oldLower) {
        existsElsewhere = true;
        break;
      }
    }
    if (existsElsewhere) return false;

    final nextShelves = <String>[];
    bool replacedShelf = false;
    for (final s in _customShelves) {
      if (s.trim().toLowerCase() == oldLower) {
        nextShelves.add(newTrim);
        replacedShelf = true;
      } else {
        nextShelves.add(s);
      }
    }
    if (!replacedShelf) nextShelves.add(newTrim);
    _customShelves = nextShelves;

    final nextBooks = List<Book>.from(_books);
    bool touchedBooks = false;
    for (var i = 0; i < nextBooks.length; i++) {
      final b = nextBooks[i];
      if (!b.customLists.any((s) => s.trim().toLowerCase() == oldLower)) {
        continue;
      }
      final updated = <String>[];
      final seen = <String>{};
      for (final s in b.customLists) {
        final next = s.trim().toLowerCase() == oldLower ? newTrim : s.trim();
        if (next.isNotEmpty && seen.add(next.toLowerCase())) {
          updated.add(next);
        }
      }
      nextBooks[i] = b.copyWith(customLists: updated);
      touchedBooks = true;
    }

    _saveCustomShelves(updateSnapshot: !touchedBooks);
    if (touchedBooks) {
      _books = nextBooks;
      _saveBooks();
    }
    notifyListeners();
    return true;
  }

  /// Deletes a user-defined collection shelf and removes it from all books.
  void deleteShelf(String name) {
    final target = name.trim().toLowerCase();
    if (target.isEmpty) return;
    _customShelves =
        _customShelves.where((s) => s.trim().toLowerCase() != target).toList();

    final nextBooks = List<Book>.from(_books);
    bool touchedBooks = false;
    for (var i = 0; i < nextBooks.length; i++) {
      final b = nextBooks[i];
      if (!b.customLists.any((s) => s.trim().toLowerCase() == target)) {
        continue;
      }
      nextBooks[i] = b.copyWith(
        customLists: b.customLists
            .where((s) => s.trim().toLowerCase() != target)
            .toList(),
      );
      touchedBooks = true;
    }

    _saveCustomShelves(updateSnapshot: !touchedBooks);
    if (touchedBooks) {
      _books = nextBooks;
      _saveBooks();
    }
    notifyListeners();
  }

  /// Toggles membership of [bookId] in [shelfName], creating the shelf if needed.
  void toggleBookInShelf(String bookId, String shelfName) {
    final clean = shelfName.trim();
    if (clean.isEmpty) return;
    final target = clean.toLowerCase();
    final idx = _books.indexWhere((b) => b.id == bookId);
    if (idx == -1) return;

    if (!_customShelves.any((s) => s.trim().toLowerCase() == target)) {
      _customShelves = [..._customShelves, clean];
      _saveCustomShelves(updateSnapshot: false);
    }

    final book = _books[idx];
    final has = book.customLists.any((s) => s.trim().toLowerCase() == target);
    final nextLists = has
        ? book.customLists
            .where((s) => s.trim().toLowerCase() != target)
            .toList()
        : [...book.customLists, clean];

    _books[idx] = book.copyWith(customLists: nextLists);
    _saveBooks();
    notifyListeners();
  }

  /// Adds multiple books to a user-defined collection shelf in one atomic save.
  int addBooksToShelf(Iterable<String> bookIds, String shelfName) {
    final clean = shelfName.trim();
    if (clean.isEmpty) return 0;
    final idSet = bookIds.toSet();
    if (idSet.isEmpty) return 0;
    final target = clean.toLowerCase();

    if (!_customShelves.any((s) => s.trim().toLowerCase() == target)) {
      _customShelves = [..._customShelves, clean];
      _saveCustomShelves(updateSnapshot: false);
    }

    int updatedCount = 0;
    final nextBooks = List<Book>.from(_books);
    for (var i = 0; i < nextBooks.length; i++) {
      final b = nextBooks[i];
      if (!idSet.contains(b.id)) continue;
      if (b.customLists.any((s) => s.trim().toLowerCase() == target)) continue;
      nextBooks[i] = b.copyWith(customLists: [...b.customLists, clean]);
      updatedCount++;
    }
    if (updatedCount > 0) {
      _books = nextBooks;
      _saveBooks();
      notifyListeners();
    } else {
      notifyListeners();
    }
    return updatedCount;
  }

  /// Moves multiple selected books to a reading status shelf in one atomic save.
  int moveBooksToStatus(Iterable<String> bookIds, ShelfStatus status) {
    final idSet = bookIds.toSet();
    if (idSet.isEmpty) return 0;
    int updatedCount = 0;
    final nextBooks = List<Book>.from(_books);
    for (var i = 0; i < nextBooks.length; i++) {
      final b = nextBooks[i];
      if (!idSet.contains(b.id) || b.shelf == status) continue;
      nextBooks[i] = b.copyWith(
        shelf: status,
        currentUnit: status == ShelfStatus.finished
            ? b.totalUnits
            : (status == ShelfStatus.tbr ? 0 : b.currentUnit),
        finishedDate: status == ShelfStatus.finished
            ? (b.finishedDate ?? DateTime.now())
            : b.finishedDate,
      );
      updatedCount++;
    }
    if (updatedCount > 0) {
      _books = nextBooks;
      _saveBooks();
      notifyListeners();
    }
    return updatedCount;
  }

  /// Changes format across multiple selected books in one atomic save.
  int moveBooksToFormat(Iterable<String> bookIds, BookFormat format) {
    final idSet = bookIds.toSet();
    if (idSet.isEmpty) return 0;
    int updatedCount = 0;
    final nextBooks = List<Book>.from(_books);
    for (var i = 0; i < nextBooks.length; i++) {
      final b = nextBooks[i];
      if (!idSet.contains(b.id) || b.format == format) continue;
      nextBooks[i] = b.copyWith(format: format);
      updatedCount++;
    }
    if (updatedCount > 0) {
      _books = nextBooks;
      _saveBooks();
      notifyListeners();
    }
    return updatedCount;
  }

  /// Real total reading minutes for [bookId], avoiding double-counting between
  /// logged sessions and imported Readest per-book statistics.
  int readingMinutesForBook(String bookId) {
    int sessionMins = 0;
    for (final s in _sessions) {
      if (s.bookId == bookId) sessionMins += s.minutesSpent;
    }
    final readestMins = _readestStats[bookId]?.totalMinutes ?? 0;
    return sessionMins >= readestMins ? sessionMins : readestMins;
  }

  /// Most recent real activity date (latest session date or finishedDate).
  DateTime? latestActivityDateForBook(String bookId) {
    DateTime? latest;
    for (final s in _sessions) {
      if (s.bookId == bookId) {
        if (latest == null || s.date.isAfter(latest)) latest = s.date;
      }
    }
    final book = bookById(bookId);
    final finished = book?.finishedDate;
    if (finished != null && (latest == null || finished.isAfter(latest))) {
      latest = finished;
    }
    return latest;
  }

  /// Deletes multiple selected books and their linked quotes/reviews/sessions.
  int removeBooksFromLibrary(Iterable<String> bookIds) {
    final idSet = bookIds.toSet();
    if (idSet.isEmpty) return 0;
    final before = _books.length;
    _books = _books.where((b) => !idSet.contains(b.id)).toList();
    final removed = before - _books.length;
    if (removed == 0) return 0;
    _quotes = _quotes.where((q) => !idSet.contains(q.bookId)).toList();
    _reviews = _reviews.where((r) => !idSet.contains(r.bookId)).toList();
    _sessions = _sessions.where((s) => !idSet.contains(s.bookId)).toList();
    for (final id in idSet) {
      _readestStats.remove(id);
    }
    _saveBooks(updateSnapshot: false);
    _saveQuotes(updateSnapshot: false);
    _saveReviews(updateSnapshot: false);
    _saveSessions(updateSnapshot: false);
    _saveReadestStats();
    notifyListeners();
    return removed;
  }

  /// Bulk-adds ISBN entries from a CSV/TXT import, fetching metadata in small
  /// batches and assigning reading status + optional collections automatically.
  Future<BulkIsbnImportSummary> bulkAddByIsbn(
    List<BulkIsbnEntry> entries, {
    ShelfStatus defaultStatus = ShelfStatus.tbr,
    String? targetCollection,
    bool updateExistingStatus = false,
    void Function(int done, int total, String label)? onProgress,
  }) async {
    int added = 0;
    int updatedExisting = 0;
    final notFound = <String>[];
    final nextBooks = List<Book>.from(_books);
    final nextShelves = List<String>.from(_customShelves);
    final shelfLower = nextShelves.map((e) => e.toLowerCase()).toSet();

    final trimmedTarget = targetCollection?.trim() ?? '';
    if (trimmedTarget.isNotEmpty &&
        shelfLower.add(trimmedTarget.toLowerCase())) {
      nextShelves.add(trimmedTarget);
    }

    int done = 0;
    const batchSize = 3;
    final palette = [
      (0xFF234D3C, 0xFFE5C896),
      (0xFF3E586B, 0xFFD9C3A3),
      (0xFF61455A, 0xFFE6CCB2),
      (0xFF8C4630, 0xFFF2CC8F),
    ];

    for (var start = 0; start < entries.length; start += batchSize) {
      final end = (start + batchSize).clamp(0, entries.length);
      final batch = entries.sublist(start, end);

      final lookups = await Future.wait(
        batch.map((entry) async {
          final existingIdx = nextBooks.indexWhere(
            (b) =>
                BulkIsbnImportService.normalizeIsbn(b.isbn) == entry.isbn,
          );
          if (existingIdx != -1) {
            return (entry: entry, existingIdx: existingIdx, fetched: null);
          }
          try {
            final fetched = await _metadataService.fetchByIsbn(entry.isbn);
            return (entry: entry, existingIdx: -1, fetched: fetched);
          } catch (_) {
            return (entry: entry, existingIdx: -1, fetched: null);
          }
        }),
      );

      for (final item in lookups) {
        final entry = item.entry;
        done++;
        onProgress?.call(done, entries.length, entry.isbn);

        final mergedCollections = <String>[
          ...entry.collections,
          if (trimmedTarget.isNotEmpty) trimmedTarget,
        ];

        final targetShelf = entry.status ?? defaultStatus;

        if (item.existingIdx != -1) {
          final cur = nextBooks[item.existingIdx];
          final tagSet = <String, String>{
            for (final t in cur.customLists) t.toLowerCase(): t,
          };
          bool tagChanged = false;
          for (final col in mergedCollections) {
            final clean = col.trim();
            if (clean.isNotEmpty &&
                tagSet.putIfAbsent(clean.toLowerCase(), () => clean) == clean &&
                !cur.customLists.any(
                  (t) => t.toLowerCase() == clean.toLowerCase(),
                )) {
              tagChanged = true;
            }
          }
          final statusChanged =
              updateExistingStatus && entry.status != null && cur.shelf != targetShelf;
          if (tagChanged || statusChanged) {
            nextBooks[item.existingIdx] = cur.copyWith(
              shelf: statusChanged ? targetShelf : cur.shelf,
              currentUnit: statusChanged && targetShelf == ShelfStatus.finished
                  ? cur.totalUnits
                  : cur.currentUnit,
              finishedDate: statusChanged && targetShelf == ShelfStatus.finished
                  ? (cur.finishedDate ?? DateTime.now())
                  : cur.finishedDate,
              customLists: tagSet.values.toList(),
            );
            updatedExisting++;
          }
          continue;
        }

        final fetched = item.fetched;
        if (fetched != null) {
          final totalUnits = fetched.totalUnits.clamp(1, 10000);
          final nextFormat = entry.format ?? fetched.format;
          final book = fetched.copyWith(
            isbn: fetched.isbn.isEmpty ? entry.isbn : fetched.isbn,
            format: nextFormat,
            shelf: targetShelf,
            totalUnits: totalUnits,
            currentUnit: targetShelf == ShelfStatus.finished ? totalUnits : 0,
            finishedDate:
                targetShelf == ShelfStatus.finished ? DateTime.now() : null,
            customLists: mergedCollections
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toSet()
                .toList(),
            inLibrary: true,
          );
          nextBooks.insert(0, book);
          added++;
        } else if (entry.title.trim().isNotEmpty) {
          // Graceful fallback when CSV provided a title even if offline/unmatched.
          final colors = palette[nextBooks.length % palette.length];
          final fallbackBook = Book(
            id: 'isbn_${entry.isbn}',
            title: entry.title.trim(),
            author: entry.author.trim().isEmpty
                ? 'Unknown author'
                : entry.author.trim(),
            isbn: entry.isbn,
            format: entry.format ?? BookFormat.physical,
            shelf: targetShelf,
            totalUnits: 300,
            currentUnit: targetShelf == ShelfStatus.finished ? 300 : 0,
            genres: const ['General'],
            moods: const [],
            tropes: const [],
            contentWarnings: const [],
            pace: ReadingPace.medium,
            publicationYear: DateTime.now().year,
            synopsis: 'Imported from CSV/TXT ISBN list.',
            coverPrimaryHex: colors.$1,
            coverAccentHex: colors.$2,
            coverMotif: CoverMotif.values[nextBooks.length % CoverMotif.values.length],
            coverUrl: OpenLibraryService.coverUrlFromIsbn(entry.isbn),
            customLists: mergedCollections
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty)
                .toSet()
                .toList(),
            finishedDate:
                targetShelf == ShelfStatus.finished ? DateTime.now() : null,
            inLibrary: true,
            language: _preferredLanguage,
            sourceProvider: 'CSV/TXT Import',
          );
          nextBooks.insert(0, fallbackBook);
          added++;
        } else {
          notFound.add(entry.isbn);
        }
      }
    }

    if (added > 0 || updatedExisting > 0 || nextShelves.length != _customShelves.length) {
      _books = nextBooks;
      _customShelves = nextShelves;
      _saveCustomShelves(updateSnapshot: false);
      _saveBooks();
      notifyListeners();
    }

    return BulkIsbnImportSummary(
      added: added,
      updatedExisting: updatedExisting,
      notFoundIsbns: notFound,
      skipped: 0,
    );
  }

  void _saveProfile({bool updateSnapshot = true}) {
    _prefs?.setString(_kProfileKey, jsonEncode(_profile.toJson()));
    if (updateSnapshot) _updateAutoSnapshot();
  }

  void updateProfile(UserProfile next) {
    _profile = next;
    _saveProfile();
    notifyListeners();
  }

  void completeOnboarding({
    required String displayName,
    required String handle,
    required String bio,
    required int avatarHex,
    required int annualGoal,
    required List<BookFormat> preferredFormats,
    required List<String> favoriteGenres,
    required List<String> favoriteMoods,
    required Set<String> excludedWarnings,
  }) {
    final cleanName = displayName.trim().isEmpty ? 'Reader' : displayName.trim();
    final cleanHandle = handle.trim().isEmpty
        ? '@${cleanName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '')}'
        : (handle.trim().startsWith('@') ? handle.trim() : '@${handle.trim()}');

    _profile = UserProfile(
      displayName: cleanName,
      handle: cleanHandle,
      bio: bio.trim(),
      avatarHex: avatarHex,
      preferredFormats: preferredFormats.isEmpty
          ? const [BookFormat.physical, BookFormat.ebook]
          : preferredFormats,
      favoriteGenres: favoriteGenres,
      favoriteMoods: favoriteMoods,
      onboardingCompleted: true,
    );
    _annualGoal = annualGoal.clamp(1, 365);
    _excludedWarnings = Set<String>.from(excludedWarnings);

    _saveProfile();
    _prefs?.setInt(_kGoalKey, _annualGoal);
    _prefs?.setStringList(_kExcludedWarningsKey, _excludedWarnings.toList());
    notifyListeners();
  }

  void reopenOnboarding() {
    _profile = _profile.copyWith(onboardingCompleted: false);
    _saveProfile();
    notifyListeners();
  }

  void toggleDarkMode() {
    _darkMode = !_darkMode;
    _prefs?.setBool(_kDarkModeKey, _darkMode);
    notifyListeners();
  }

  void setAnnualGoal(int goal) {
    _annualGoal = goal.clamp(1, 365);
    _prefs?.setInt(_kGoalKey, _annualGoal);
    notifyListeners();
  }

  /// Stores the user's optional Google Books API key strictly on-device
  /// (intentionally excluded from exported JSON backups so keys aren't leaked).
  void setGoogleBooksApiKey(String key) {
    _googleBooksApiKey = key.trim();
    if (_googleBooksApiKey.isEmpty) {
      _prefs?.remove(_kGoogleBooksApiKey);
    } else {
      _prefs?.setString(_kGoogleBooksApiKey, _googleBooksApiKey);
    }
    notifyListeners();
  }

  void setPreferredLanguage(String isoCode) {
    _preferredLanguage = isoCode.trim();
    _prefs?.setString(_kPreferredLanguageKey, _preferredLanguage);
    notifyListeners();
  }

  void toggleShowSocialPreview(bool enabled) {
    _showSocialPreview = enabled;
    _prefs?.setBool(_kSocialPreviewKey, _showSocialPreview);
    notifyListeners();
  }

  void toggleExcludedWarning(String warning) {
    if (_excludedWarnings.contains(warning)) {
      _excludedWarnings.remove(warning);
    } else {
      _excludedWarnings.add(warning);
    }
    _prefs?.setStringList(_kExcludedWarningsKey, _excludedWarnings.toList());
    notifyListeners();
  }

  /// Adds an existing catalog/API book into the user's persisted library,
  /// letting the user override format, total units, shelf, and audio speed.
  void addToLibrary(
    String bookId, {
    ShelfStatus shelf = ShelfStatus.tbr,
    BookFormat? format,
    int? totalUnits,
    double? audioSpeed,
  }) {
    final libIdx = _books.indexWhere((b) => b.id == bookId);
    if (libIdx != -1) {
      final existing = _books[libIdx];
      final nextFormat = format ?? existing.format;
      final nextTotal = (totalUnits ?? existing.totalUnits).clamp(1, 10000);
      _books[libIdx] = existing.copyWith(
        format: nextFormat,
        totalUnits: nextTotal,
        audioSpeed: audioSpeed ?? existing.audioSpeed,
      );
      moveShelf(bookId, shelf);
      return;
    }
    final cacheIdx = _catalogCache.indexWhere((b) => b.id == bookId);
    if (cacheIdx == -1) return;
    final src = _catalogCache[cacheIdx];
    final nextTotal = (totalUnits ?? src.totalUnits).clamp(1, 10000);
    final added = src.copyWith(
      inLibrary: true,
      format: format ?? src.format,
      totalUnits: nextTotal,
      audioSpeed: audioSpeed ?? src.audioSpeed,
      shelf: shelf,
      currentUnit: shelf == ShelfStatus.finished ? nextTotal : 0,
      finishedDate: shelf == ShelfStatus.finished ? DateTime.now() : null,
    );
    _books = [added, ..._books];
    if (shelf == ShelfStatus.finished) {
      _recordSession(added, added.totalUnits);
    }
    _saveBooks();
    notifyListeners();
  }

  /// Persists edits to any book property (title, author, format, length, cover,
  /// synopsis, genres, moods, tropes, content warnings, pace, custom lists).
  void updateBook(Book updated) {
    final libIdx = _books.indexWhere((b) => b.id == updated.id);
    if (libIdx != -1) {
      final normalized = updated.copyWith(
        currentUnit: updated.currentUnit.clamp(0, updated.totalUnits),
      );
      _books[libIdx] = normalized;
      _saveBooks();
      notifyListeners();
      return;
    }
    final cacheIdx = _catalogCache.indexWhere((b) => b.id == updated.id);
    if (cacheIdx != -1) {
      _catalogCache[cacheIdx] = updated;
      notifyListeners();
    }
  }

  void removeFromLibrary(String bookId) {
    _books = _books.where((b) => b.id != bookId).toList();
    _quotes = _quotes.where((q) => q.bookId != bookId).toList();
    _reviews = _reviews.where((r) => r.bookId != bookId).toList();
    _sessions = _sessions.where((s) => s.bookId != bookId).toList();
    _readestStats.remove(bookId);
    _saveBooks();
    _saveQuotes();
    _saveReviews();
    _saveSessions();
    _saveReadestStats();
    notifyListeners();
  }

  void addCustomBook({
    required String title,
    required String author,
    required String isbn,
    required BookFormat format,
    required int totalUnits,
    ShelfStatus shelf = ShelfStatus.tbr,
    String? coverUrl,
    String synopsis = '',
    List<String> moods = const [],
    List<String> genres = const [],
  }) {
    final id = _nextId('manual');
    final palette = [
      (0xFF2B5243, 0xFFE5C896),
      (0xFF8C3B2F, 0xFFF2CC8F),
      (0xFF3E4A6D, 0xFFD9C3A3),
      (0xFF4A313D, 0xFFE6CCB2),
      (0xFF354F5E, 0xFFCAD2C5),
    ];
    final choice = palette[_books.length % palette.length];
    final cleanedIsbn = isbn.trim();
    final effectiveCover = (coverUrl != null && coverUrl.trim().isNotEmpty)
        ? coverUrl.trim()
        : (cleanedIsbn.length >= 10
            ? OpenLibraryService.coverUrlFromIsbn(cleanedIsbn)
            : null);

    final newBook = Book(
      id: id,
      title: title.trim(),
      author: author.trim(),
      isbn: cleanedIsbn,
      format: format,
      shelf: shelf,
      totalUnits: totalUnits.clamp(1, 5000),
      currentUnit: shelf == ShelfStatus.finished ? totalUnits.clamp(1, 5000) : 0,
      genres: genres.isEmpty ? const ['General'] : genres,
      moods: moods,
      tropes: const [],
      contentWarnings: const [],
      pace: ReadingPace.medium,
      publicationYear: DateTime.now().year,
      synopsis: synopsis.trim().isEmpty
          ? 'Added manually to your Awraqio library.'
          : synopsis.trim(),
      coverPrimaryHex: choice.$1,
      coverAccentHex: choice.$2,
      coverMotif: CoverMotif.values[_books.length % CoverMotif.values.length],
      coverUrl: effectiveCover,
      finishedDate: shelf == ShelfStatus.finished ? DateTime.now() : null,
      inLibrary: true,
      language: _preferredLanguage,
      sourceProvider: 'Manual',
    );
    _books = [newBook, ..._books];
    if (shelf == ShelfStatus.finished) {
      _recordSession(newBook, newBook.totalUnits);
    }
    _saveBooks();
    notifyListeners();
  }

  Book? lookupByIsbn(String isbn) {
    final cleaned = isbn.replaceAll(RegExp(r'[^0-9Xx]'), '');
    if (cleaned.isEmpty) return null;
    for (final b in [..._books, ..._catalogCache]) {
      if (b.isbn.replaceAll(RegExp(r'[^0-9Xx]'), '') == cleaned) {
        return b;
      }
    }
    return null;
  }

  Future<Book?> lookupByIsbnOnline(String isbn) async {
    final local = lookupByIsbn(isbn);
    if (local != null) return local;
    final remote = await _metadataService.fetchByIsbn(isbn);
    if (remote == null) return null;
    upsertExternalBook(remote);
    return remote;
  }

  Future<List<Book>> searchOnline(
    String query, {
    String? languageCode,
    SearchMode mode = SearchMode.books,
  }) async {
    final remote = await _metadataService.searchBooks(
      query,
      languageCode: languageCode,
      mode: mode,
    );
    for (final book in remote) {
      upsertExternalBook(book, notify: false);
    }
    return remote;
  }

  void upsertExternalBook(Book book, {bool notify = true}) {
    final inLib = _books.any((b) => b.id == book.id);
    if (inLib) return;
    final idx = _catalogCache.indexWhere((b) => b.id == book.id);
    if (idx == -1) {
      _catalogCache = [..._catalogCache, book];
    } else {
      _catalogCache[idx] = book;
    }
    if (notify) notifyListeners();
  }

  void moveShelf(String bookId, ShelfStatus newShelf) {
    final idx = _books.indexWhere((b) => b.id == bookId);
    if (idx == -1) {
      addToLibrary(bookId, shelf: newShelf);
      return;
    }
    final b = _books[idx];
    int nextUnit = b.currentUnit;
    DateTime? finishedDate = b.finishedDate;
    bool clearFinished = false;
    int delta = 0;

    if (newShelf == ShelfStatus.finished) {
      delta = (b.totalUnits - b.currentUnit).clamp(0, b.totalUnits);
      nextUnit = b.totalUnits;
      finishedDate = DateTime.now();
    } else if (newShelf == ShelfStatus.tbr) {
      nextUnit = 0;
      clearFinished = true;
    } else {
      clearFinished = true;
    }

    final updated = b.copyWith(
      shelf: newShelf,
      currentUnit: nextUnit,
      finishedDate: finishedDate,
      clearFinishedDate: clearFinished,
      inLibrary: true,
    );
    _books[idx] = updated;
    if (delta > 0) _recordSession(updated, delta);
    _saveBooks();
    notifyListeners();
  }

  void updateProgress(
    String bookId, {
    required int currentUnit,
    double? audioSpeed,
  }) {
    final idx = _books.indexWhere((b) => b.id == bookId);
    if (idx == -1) return;
    final b = _books[idx];
    final clamped = currentUnit.clamp(0, b.totalUnits);
    final delta = (clamped - b.currentUnit).clamp(0, b.totalUnits);
    final finished = clamped >= b.totalUnits;

    final updated = b.copyWith(
      currentUnit: clamped,
      audioSpeed: audioSpeed ?? b.audioSpeed,
      shelf: finished
          ? ShelfStatus.finished
          : (b.shelf == ShelfStatus.tbr && clamped > 0
              ? ShelfStatus.reading
              : b.shelf),
      finishedDate: finished ? DateTime.now() : b.finishedDate,
    );
    _books[idx] = updated;
    if (delta > 0) _recordSession(updated, delta);
    _saveBooks();
    notifyListeners();
  }

  void _recordSession(Book book, int unitsDelta) {
    if (unitsDelta <= 0) return;
    int pagesEq;
    int mins;
    switch (book.format) {
      case BookFormat.audiobook:
        mins = unitsDelta;
        pagesEq = (unitsDelta * 0.6).round();
        break;
      case BookFormat.comic:
        pagesEq = unitsDelta * 18;
        mins = unitsDelta * 10;
        break;
      case BookFormat.physical:
      case BookFormat.ebook:
        pagesEq = unitsDelta;
        mins = (unitsDelta * 1.4).round();
        break;
    }
    _sessions = [
      ReadingSession(
        id: _nextId('s'),
        bookId: book.id,
        date: DateTime.now(),
        unitsDelta: unitsDelta,
        pagesEquivalent: pagesEq.clamp(1, 5000),
        minutesSpent: mins.clamp(1, 600),
        format: book.format,
      ),
      ..._sessions,
    ];
    _saveSessions();
  }

  void setBookRating(String bookId, double? rating) {
    final idx = _books.indexWhere((b) => b.id == bookId);
    if (idx == -1) return;
    _books[idx] = rating == null
        ? _books[idx].copyWith(clearRating: true)
        : _books[idx].copyWith(userRating: rating);
    _saveBooks();
    notifyListeners();
  }

  void addQuote({
    required String bookId,
    required String text,
    required String locationLabel,
    String personalNote = '',
    List<String> tags = const [],
    bool isPrivate = false,
  }) {
    final quote = QuoteNote(
      id: _nextId('q'),
      bookId: bookId,
      text: text.trim(),
      locationLabel: locationLabel.trim().isEmpty ? 'Note' : locationLabel.trim(),
      createdAt: DateTime.now(),
      personalNote: personalNote.trim(),
      tags: tags,
      isPrivate: isPrivate,
    );
    _quotes = [quote, ..._quotes];
    _saveQuotes();
    notifyListeners();
  }

  void deleteQuote(String quoteId) {
    _quotes = _quotes.where((q) => q.id != quoteId).toList();
    _saveQuotes();
    notifyListeners();
  }

  void addReview({
    required String bookId,
    required double rating,
    required String body,
    required List<String> moodTags,
    required bool containsSpoilers,
  }) {
    final review = BookReview(
      id: _nextId('r'),
      bookId: bookId,
      reviewerName: _profile.displayName,
      reviewerHandle: _profile.handle,
      rating: rating,
      body: body.trim(),
      moodTags: moodTags,
      createdAt: DateTime.now(),
      containsSpoilers: containsSpoilers,
      likes: 0,
      isLocalMine: true,
    );
    _reviews = [review, ..._reviews];
    setBookRating(bookId, rating);
    _saveReviews();
    notifyListeners();
  }

  void toggleLikeActivity(String activityId) {
    final idx = _previewActivity.indexWhere((a) => a.id == activityId);
    if (idx == -1) return;
    final a = _previewActivity[idx];
    final nextLiked = !a.likedByMe;
    _previewActivity[idx] = a.copyWith(
      likedByMe: nextLiked,
      likes: a.likes + (nextLiked ? 1 : -1),
    );
    notifyListeners();
  }

  void sendBuddyMessage(String buddyReadId, String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final idx = _previewBuddyReads.indexWhere((b) => b.id == buddyReadId);
    if (idx == -1) return;
    final br = _previewBuddyReads[idx];
    final msg = BuddyMessage(
      id: _nextId('m'),
      authorName: _profile.displayName,
      text: trimmed,
      milestonePercent: br.myProgressPercent,
      timeLabel: 'Just now (local preview)',
      isMe: true,
    );
    _previewBuddyReads[idx] = br.copyWith(messages: [...br.messages, msg]);
    notifyListeners();
  }

  void setAutoFinishThreshold(int percent) {
    _autoFinishThreshold = percent.clamp(80, 100);
    _prefs?.setInt(_kAutoFinishThresholdKey, _autoFinishThreshold);
    _updateAutoSnapshot();
    notifyListeners();
  }

  /// Stores KoSync connection config locally only (never exported in JSON backups)
  /// so it's ready once the user's laptop server endpoint is live.
  void saveKosyncConfig({
    required bool enabled,
    required String serverUrl,
    required String username,
  }) {
    _kosyncEnabled = enabled;
    _kosyncServerUrl = serverUrl.trim();
    _kosyncUsername = username.trim();
    _prefs?.setBool(_kKosyncEnabledKey, _kosyncEnabled);
    _prefs?.setString(_kKosyncServerUrlKey, _kosyncServerUrl);
    _prefs?.setString(_kKosyncUsernameKey, _kosyncUsername);
    notifyListeners();
  }

  Future<void> setObsidianFolder({
    required String uri,
    required String label,
  }) async {
    _obsidianFolderUri = uri.trim();
    _obsidianFolderLabel = label.trim();
    if (_obsidianFolderUri.startsWith('content://')) {
      await AndroidNativeService.persistTreePermission(_obsidianFolderUri);
    }
    await _prefs?.setString(_kObsidianUriKey, _obsidianFolderUri);
    await _prefs?.setString(_kObsidianLabelKey, _obsidianFolderLabel);
    notifyListeners();
  }

  Future<void> clearObsidianFolder() async {
    _obsidianFolderUri = '';
    _obsidianFolderLabel = '';
    _lastObsidianSyncAt = null;
    await _prefs?.remove(_kObsidianUriKey);
    await _prefs?.remove(_kObsidianLabelKey);
    await _prefs?.remove(_kObsidianLastSyncKey);
    notifyListeners();
  }

  /// Reads all `.md` files from the configured Obsidian vault folder
  /// and merges book progress + Journal highlights without duplicating quotes.
  Future<BackupImportResult> syncObsidianFolder() async {
    if (_obsidianFolderUri.isEmpty) {
      return const BackupImportResult(
        success: false,
        message: 'Choose an Obsidian vault folder first.',
      );
    }

    final parsedBooks = <ParsedReadestBook>[];
    int filesScanned = 0;
    if (_obsidianFolderUri.startsWith('content://')) {
      final readResult =
          await AndroidNativeService.readMarkdownFilesFromTreeWithError(
        _obsidianFolderUri,
      );
      if (readResult.error != null) {
        return BackupImportResult(
          success: false,
          message: '${readResult.error} Re-select the folder and try again.',
        );
      }
      final docs = readResult.files;
      filesScanned = docs.length;
      if (docs.isEmpty) {
        return const BackupImportResult(
          success: false,
          message:
              '0 .md files found in that folder. Open the book in Readest and tap Push Notes to Obsidian, or re-pick the folder.',
        );
      }
      for (final doc in docs) {
        final parsed = ReadestImportService.parseObsidianMarkdown(
          doc['content'] ?? '',
          fallbackTitle: doc['name'] ?? '',
        );
        if (parsed != null) parsedBooks.add(parsed);
      }
    } else if (!kIsWeb) {
      final dirPath = _obsidianFolderUri.startsWith('file://')
          ? Uri.parse(_obsidianFolderUri).toFilePath()
          : _obsidianFolderUri;
      final dir = Directory(dirPath);
      if (!await dir.exists()) {
        return const BackupImportResult(
          success: false,
          message: 'Obsidian folder no longer exists on this device.',
        );
      }
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is File && entity.path.toLowerCase().endsWith('.md')) {
          filesScanned++;
          try {
            final content = await entity.readAsString();
            final name = entity.uri.pathSegments.last;
            final parsed = ReadestImportService.parseObsidianMarkdown(
              content,
              fallbackTitle: name,
            );
            if (parsed != null) parsedBooks.add(parsed);
          } catch (_) {}
        }
      }
    }

    if (parsedBooks.isEmpty) {
      return BackupImportResult(
        success: false,
        message:
            'Scanned $filesScanned .md ${filesScanned == 1 ? 'file' : 'files'}, but found no Readest book notes.',
      );
    }

    final totalParsedQuotes =
        parsedBooks.fold<int>(0, (sum, b) => sum + b.quotes.length);
    final res = await importReadestBundle(
      ReadestParseBundle(
        books: parsedBooks,
        notices: totalParsedQuotes == 0
            ? const [
                'Those .md files had 0 highlights under # Highlights — in Readest, push notes or check excluded highlight styles.',
              ]
            : const [],
      ),
      sourceLabel: 'Obsidian',
    );
    if (res.success) {
      final now = DateTime.now();
      _lastObsidianSyncAt = now;
      await _prefs?.setString(_kObsidianLastSyncKey, now.toIso8601String());
      notifyListeners();
    }
    return BackupImportResult(
      success: res.success,
      message: 'Scanned $filesScanned .md · ${res.message}',
      booksCount: res.booksCount,
      quotesCount: res.quotesCount,
      sessionsCount: res.sessionsCount,
    );
  }

  /// Idempotently merges books, highlights, reading sessions, and per-book
  /// Readest statistics into the user's local library without downgrading status.
  Future<BackupImportResult> importReadestBundle(
    ReadestParseBundle bundle, {
    String sourceLabel = 'Readest',
  }) async {
    int booksTouched = 0;
    int quotesAdded = 0;
    int sessionsAdded = 0;
    final palette = [
      (0xFF234D3C, 0xFFE5C896),
      (0xFF3E586B, 0xFFD9C3A3),
      (0xFF61455A, 0xFFE6CCB2),
      (0xFF8C4630, 0xFFF2CC8F),
    ];

    final existingQuotes = _quotes
        .map((q) => '${q.bookId}::${ReadestImportService.normalizeKey(q.text)}')
        .toSet();
    final existingSessions = _sessions
        .map((s) =>
            '${s.bookId}::${s.date.year}-${s.date.month}-${s.date.day}::${s.minutesSpent}::${s.pagesEquivalent}')
        .toSet();

    final extToLocalId = <String, String>{};
    final titleToLocalId = <String, String>{};
    for (final b in _books) {
      extToLocalId[b.id] = b.id;
      titleToLocalId[ReadestImportService.normalizeKey(b.title)] = b.id;
    }

    final nextBooks = List<Book>.from(_books);
    final nextQuotes = List<QuoteNote>.from(_quotes);
    final nextSessions = List<ReadingSession>.from(_sessions);
    final nextStats = Map<String, ReadestBookStats>.from(_readestStats);

    for (final incoming in bundle.books) {
      final normTitle = ReadestImportService.normalizeKey(incoming.title);
      final normAuthor = ReadestImportService.normalizeKey(incoming.author);
      final cleanIsbn = incoming.isbn.replaceAll(RegExp(r'[^0-9Xx]'), '');

      int matchIdx = nextBooks.indexWhere((b) => b.id == incoming.externalId);
      if (matchIdx == -1 && cleanIsbn.length >= 10) {
        matchIdx = nextBooks.indexWhere(
          (b) => b.isbn.replaceAll(RegExp(r'[^0-9Xx]'), '') == cleanIsbn,
        );
      }
      if (matchIdx == -1) {
        matchIdx = nextBooks.indexWhere((b) {
          final bt = ReadestImportService.normalizeKey(b.title);
          final ba = ReadestImportService.normalizeKey(b.author);
          if (bt != normTitle) return false;
          if (normAuthor.isEmpty ||
              normAuthor == 'unknown author' ||
              ba.isEmpty ||
              ba == 'unknown author') {
            return true;
          }
          return ba == normAuthor || ba.contains(normAuthor) || normAuthor.contains(ba);
        });
      }

      final desiredShelf = ReadestImportService.resolveShelf(
        progressFraction: incoming.progressFraction,
        explicitStatus: incoming.explicitStatus,
        autoFinishThresholdPercent: _autoFinishThreshold,
      );

      String localBookId;
      if (matchIdx != -1) {
        final existing = nextBooks[matchIdx];
        localBookId = existing.id;
        // Non-destructive: never downgrade Finished back to Reading/TBR.
        final mergedShelf = existing.shelf == ShelfStatus.finished
            ? ShelfStatus.finished
            : (desiredShelf == ShelfStatus.finished
                ? ShelfStatus.finished
                : (desiredShelf == ShelfStatus.reading &&
                        existing.shelf == ShelfStatus.tbr
                    ? ShelfStatus.reading
                    : existing.shelf));

        final totalUnits = (existing.totalUnits <= 1 ||
                (existing.totalUnits == 300 && incoming.totalUnits != 300))
            ? incoming.totalUnits
            : existing.totalUnits;
        final incomingUnit = mergedShelf == ShelfStatus.finished
            ? totalUnits
            : (incoming.progressFraction * totalUnits).round();
        final mergedUnit = incomingUnit > existing.currentUnit
            ? incomingUnit
            : existing.currentUnit;
        final mergedTags = {...existing.customLists, ...incoming.tags}.toList();
        final hasPlaceholderSynopsis = existing.synopsis.trim().isEmpty ||
            existing.synopsis.startsWith('Imported from ') ||
            existing.synopsis.startsWith('Added manually ');

        nextBooks[matchIdx] = existing.copyWith(
          isbn: existing.isbn.isEmpty ? incoming.isbn : existing.isbn,
          language:
              existing.language.isEmpty ? incoming.language : existing.language,
          synopsis: (hasPlaceholderSynopsis && incoming.synopsis.isNotEmpty)
              ? incoming.synopsis
              : existing.synopsis,
          shelf: mergedShelf,
          currentUnit: mergedUnit.clamp(0, totalUnits),
          totalUnits: totalUnits,
          coverUrl: (existing.coverUrl == null || existing.coverUrl!.isEmpty)
              ? incoming.coverUrl
              : existing.coverUrl,
          finishedDate: mergedShelf == ShelfStatus.finished
              ? (existing.finishedDate ?? incoming.finishedDate ?? DateTime.now())
              : existing.finishedDate,
          customLists: mergedTags,
        );
        booksTouched++;
      } else {
        localBookId = incoming.externalId;
        final totalUnits = incoming.totalUnits.clamp(1, 10000);
        final currentUnit = desiredShelf == ShelfStatus.finished
            ? totalUnits
            : (incoming.progressFraction * totalUnits).round().clamp(0, totalUnits);
        final colors = palette[nextBooks.length % palette.length];
        nextBooks.insert(
          0,
          Book(
            id: localBookId,
            title: incoming.title,
            author: incoming.author,
            isbn: incoming.isbn,
            format: incoming.format,
            shelf: desiredShelf,
            totalUnits: totalUnits,
            currentUnit: currentUnit,
            genres: const ['General'],
            moods: const [],
            tropes: const [],
            contentWarnings: const [],
            pace: ReadingPace.medium,
            publicationYear: incoming.publicationYear,
            synopsis: incoming.synopsis.isNotEmpty
                ? incoming.synopsis
                : 'Imported from $sourceLabel.',
            coverPrimaryHex: colors.$1,
            coverAccentHex: colors.$2,
            coverMotif: CoverMotif.values[nextBooks.length % CoverMotif.values.length],
            coverUrl: incoming.coverUrl,
            customLists: incoming.tags,
            finishedDate: desiredShelf == ShelfStatus.finished
                ? (incoming.finishedDate ?? DateTime.now())
                : null,
            inLibrary: true,
            language: incoming.language,
            sourceProvider: incoming.source,
          ),
        );
        booksTouched++;
      }

      extToLocalId[incoming.externalId] = localBookId;
      titleToLocalId[normTitle] = localBookId;

      if (incoming.stats != null) {
        nextStats[localBookId] = incoming.stats!;
      }

      for (final q in incoming.quotes) {
        final dedupKey = '$localBookId::${ReadestImportService.normalizeKey(q.text)}';
        if (existingQuotes.contains(dedupKey)) continue;
        existingQuotes.add(dedupKey);
        nextQuotes.insert(
          0,
          QuoteNote(
            id: 'rq_${DateTime.now().microsecondsSinceEpoch}_$quotesAdded',
            bookId: localBookId,
            text: q.text,
            locationLabel: q.locationLabel,
            createdAt: q.createdAt ?? DateTime.now(),
            personalNote: q.personalNote,
            tags: q.tags,
          ),
        );
        quotesAdded++;
      }
    }

    for (final s in bundle.sessions) {
      final localId = extToLocalId[s.externalBookId] ??
          titleToLocalId[ReadestImportService.normalizeKey(s.bookTitle)] ??
          (s.externalBookId.isNotEmpty ? s.externalBookId : 'readest_unknown');
      final dedup =
          '$localId::${s.date.year}-${s.date.month}-${s.date.day}::${s.minutesSpent}::${s.pagesRead}';
      if (existingSessions.contains(dedup)) continue;
      existingSessions.add(dedup);
      nextSessions.insert(
        0,
        ReadingSession(
          id: 'rs_${DateTime.now().microsecondsSinceEpoch}_$sessionsAdded',
          bookId: localId,
          date: s.date,
          unitsDelta: s.pagesRead > 0 ? s.pagesRead : s.minutesSpent,
          pagesEquivalent: s.pagesRead > 0 ? s.pagesRead : (s.minutesSpent * 0.6).round(),
          minutesSpent: s.minutesSpent.clamp(1, 720),
          format: BookFormat.ebook,
        ),
      );
      sessionsAdded++;
    }

    // Attach standalone book stats entries matched by external id or title.
    bundle.bookStats.forEach((key, stat) {
      final mapped = extToLocalId[key] ??
          extToLocalId['readest_$key'] ??
          titleToLocalId[ReadestImportService.normalizeKey(key)];
      if (mapped != null) {
        nextStats[mapped] = stat;
      }
    });

    _books = nextBooks;
    _quotes = nextQuotes;
    _sessions = nextSessions;
    _readestStats = nextStats;

    _saveBooks(updateSnapshot: false);
    _saveQuotes(updateSnapshot: false);
    _saveSessions(updateSnapshot: false);
    _saveReadestStats(updateSnapshot: false);
    await saveBackupToLocalFile();
    notifyListeners();

    final noticeSuffix =
        bundle.notices.isNotEmpty ? ' Note: ${bundle.notices.first}' : '';
    return BackupImportResult(
      success: true,
      message:
          'Synced $booksTouched ${booksTouched == 1 ? 'book' : 'books'}, $quotesAdded new ${quotesAdded == 1 ? 'highlight' : 'highlights'}, and $sessionsAdded ${sessionsAdded == 1 ? 'session' : 'sessions'} from $sourceLabel.$noticeSuffix',
      booksCount: booksTouched,
      quotesCount: quotesAdded,
      sessionsCount: sessionsAdded,
    );
  }

  /// Count of library books missing either a cover image or a real synopsis.
  int get booksNeedingMetadataCount => _books.where(_needsEnrichment).length;

  bool _needsEnrichment(Book b) {
    final missingCover = b.coverUrl == null || b.coverUrl!.trim().isEmpty;
    final missingSynopsis = b.synopsis.trim().isEmpty ||
        b.synopsis.startsWith('Imported from ') ||
        b.synopsis.startsWith('Added manually ') ||
        b.synopsis.startsWith('Fetched live from ');
    return missingCover || missingSynopsis;
  }

  /// Normalizes author strings such as "Tolstoy, Leo" or
  /// "Maxime J. Durand (Void Herald)" for catalog lookups.
  static String cleanAuthorForSearch(String author) {
    var cleaned = author
        .replaceAll(RegExp(r'\s*\([^)]*\)'), '')
        .replaceAll(RegExp(r'\s*\[[^\]]*\]'), '')
        .trim();
    if (cleaned.isEmpty ||
        cleaned.toLowerCase() == 'unknown author' ||
        cleaned.toLowerCase() == 'unknown') {
      return '';
    }
    // Keep only the first author if multiple are listed via semicolons/slashes.
    cleaned = cleaned.split(RegExp(r'\s*[;/]\s*')).first.trim();
    // Convert "Last, First" into "First Last" when there is a single comma.
    final commaParts = cleaned.split(',');
    if (commaParts.length == 2) {
      final first = commaParts[1].trim();
      final last = commaParts[0].trim();
      if (first.isNotEmpty && last.isNotEmpty) {
        cleaned = '$first $last';
      }
    }
    return cleaned.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  static bool _hasRealBookSynopsis(String synopsis) {
    final s = synopsis.trim();
    return s.isNotEmpty &&
        !s.startsWith('Imported from ') &&
        !s.startsWith('Added manually ') &&
        !s.startsWith('Fetched live from ');
  }

  static bool _hasUsableCover(Book b) =>
      b.coverUrl != null && b.coverUrl!.trim().isNotEmpty;

  /// Picks the highest-scoring title+author match from [candidates], giving
  /// strong preference to editions that actually include a cover image.
  static Book? selectBestMetadataMatch(
    List<Book> candidates, {
    required String title,
    String author = '',
    bool requireCover = false,
    bool requireSynopsis = false,
  }) {
    final cleanTitle = ReadestImportService.cleanTitleForSearch(title);
    final normTitle = ReadestImportService.normalizeKey(
      cleanTitle.isNotEmpty ? cleanTitle : title,
    );
    if (normTitle.isEmpty) return null;

    final titleTokens = normTitle
        .split(' ')
        .where((t) => t.length > 1)
        .toSet();
    final cleanAuthor = cleanAuthorForSearch(author);
    final normAuthor = ReadestImportService.normalizeKey(cleanAuthor);
    final authorTokens = normAuthor
        .split(' ')
        .where((t) => t.length > 1)
        .toSet();

    Book? best;
    double bestScore = -1;

    for (final cand in candidates) {
      final hasCover = _hasUsableCover(cand);
      final hasSyn = _hasRealBookSynopsis(cand.synopsis);
      if (requireCover && !hasCover) continue;
      if (requireSynopsis && !hasSyn) continue;

      final candCleanTitle =
          ReadestImportService.cleanTitleForSearch(cand.title);
      final ct = ReadestImportService.normalizeKey(
        candCleanTitle.isNotEmpty ? candCleanTitle : cand.title,
      );
      if (ct.isEmpty) continue;
      final candTitleTokens = ct.split(' ').where((t) => t.length > 1).toSet();

      double titleScore = 0;
      if (ct == normTitle) {
        titleScore = 100;
      } else if (ct.startsWith(normTitle) || normTitle.startsWith(ct)) {
        titleScore = 72;
      } else if (ct.contains(normTitle) || normTitle.contains(ct)) {
        titleScore = 62;
      } else if (titleTokens.isNotEmpty) {
        final hits = titleTokens.where(candTitleTokens.contains).length;
        if (hits > 0) {
          titleScore = 58.0 * (hits / titleTokens.length);
        }
      }
      // Require meaningful title match so unrelated covers never slip in.
      if (titleScore < 40) continue;

      double authorScore = 0;
      if (authorTokens.isNotEmpty) {
        final candNormAuthor =
            ReadestImportService.normalizeKey(cleanAuthorForSearch(cand.author));
        if (candNormAuthor.isNotEmpty) {
          final candAuthorTokens =
              candNormAuthor.split(' ').where((t) => t.length > 1).toSet();
          final hits = authorTokens.where(candAuthorTokens.contains).length;
          final lastMatch = authorTokens.last.length > 1 &&
              candAuthorTokens.contains(authorTokens.last);
          if (hits == authorTokens.length && authorTokens.isNotEmpty) {
            authorScore = 60;
          } else if (lastMatch || hits >= 2) {
            authorScore = 48;
          } else if (hits > 0) {
            authorScore = 24;
          } else {
            authorScore = -25;
          }
        }
      }

      double total = titleScore + authorScore;
      // Strongly prefer editions that carry a cover when title+author match.
      if (hasCover) total += 35;
      if (_hasRealBookSynopsis(cand.synopsis)) total += 8;
      if (cand.isbn.replaceAll(RegExp(r'[^0-9Xx]'), '').length >= 10) {
        total += 5;
      }
      total += CompositeBookService.scoreBook(
            cand,
            query: cleanAuthor.isNotEmpty ? '$cleanTitle $cleanAuthor' : cleanTitle,
          ) *
          0.12;

      if (total > bestScore) {
        bestScore = total;
        best = cand;
      }
    }

    return best;
  }

  Future<List<Book>> _fetchCandidatesForTitleAuthor({
    required String title,
    String author = '',
    String isbn = '',
  }) async {
    final cleanTitle = ReadestImportService.cleanTitleForSearch(title);
    final baseTitle = cleanTitle.isNotEmpty ? cleanTitle : title.trim();
    final cleanAuthor = cleanAuthorForSearch(author);

    final pool = <Book>[];
    final seenIds = <String>{};

    void addAll(List<Book> items) {
      for (final item in items) {
        if (seenIds.add(item.id)) pool.add(item);
      }
    }

    Future<void> tryQuery(String q) async {
      if (q.trim().isEmpty) return;
      final res = await _metadataService.searchBooks(q.trim(), limit: 8);
      addAll(res);
    }

    // 1. Primary query: title + author combo (best precision).
    if (cleanAuthor.isNotEmpty) {
      await tryQuery('$baseTitle $cleanAuthor');
    }

    // 2. Fallback: cleaned title alone when combo yielded no covered match.
    if (selectBestMetadataMatch(
          pool,
          title: baseTitle,
          author: cleanAuthor,
          requireCover: true,
        ) ==
        null) {
      await tryQuery(baseTitle);
    }

    // 3. Fallback: strip subtitle/collection suffix (e.g. "and Other Stories", ": ...").
    if (selectBestMetadataMatch(
          pool,
          title: baseTitle,
          author: cleanAuthor,
          requireCover: true,
        ) ==
        null) {
      final shortened = baseTitle
          .replaceAll(RegExp(r'\s+and\s+other\s+stories.*$', caseSensitive: false), '')
          .split(':')
          .first
          .trim();
      if (shortened.isNotEmpty &&
          shortened.toLowerCase() != baseTitle.toLowerCase() &&
          shortened.split(' ').length >= 2) {
        await tryQuery(
          cleanAuthor.isNotEmpty ? '$shortened $cleanAuthor' : shortened,
        );
      }
    }

    // 4. Optional ISBN fallback if still no covered match.
    final cleanIsbn = isbn.replaceAll(RegExp(r'[^0-9Xx]'), '');
    if (cleanIsbn.length >= 10 &&
        selectBestMetadataMatch(
              pool,
              title: baseTitle,
              author: cleanAuthor,
              requireCover: true,
            ) ==
            null) {
      final byIsbn = await _metadataService.fetchByIsbn(cleanIsbn);
      if (byIsbn != null) addAll([byIsbn]);
    }

    return pool;
  }

  /// Looks up the first best-fit cover and metadata matching [title] + [author]
  /// (with optional [isbn] fallback). Used by CoverPickerField and bulk import.
  Future<Book?> findBestCoverAndMetadata({
    required String title,
    String author = '',
    String isbn = '',
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return null;
    try {
      final pool = await _fetchCandidatesForTitleAuthor(
        title: trimmed,
        author: author,
        isbn: isbn,
      );
      if (pool.isEmpty) return null;
      return selectBestMetadataMatch(
            pool,
            title: trimmed,
            author: author,
            requireCover: true,
          ) ??
          selectBestMetadataMatch(pool, title: trimmed, author: author);
    } catch (_) {
      return null;
    }
  }

  /// Fetches missing covers, synopses, ISBNs, and genres from Open Library,
  /// AniList, and Google Books using title+author matching (preferring matches
  /// with covers) without touching shelf, progress, rating, or quotes.
  Future<({int updated, int checked})> enrichLibraryMetadata({
    void Function(int done, int total)? onProgress,
  }) async {
    final targets = _books.where(_needsEnrichment).toList();
    if (targets.isEmpty) return (updated: 0, checked: 0);

    int updatedCount = 0;
    int done = 0;
    final nextBooks = List<Book>.from(_books);
    const batchSize = 4;

    for (var start = 0; start < targets.length; start += batchSize) {
      final end = (start + batchSize).clamp(0, targets.length);
      final batch = targets.sublist(start, end);
      bool batchUpdated = false;

      final results = await Future.wait(
        batch.map((book) async {
          try {
            final pool = await _fetchCandidatesForTitleAuthor(
              title: book.title,
              author: book.author,
              isbn: book.isbn,
            );
            if (pool.isEmpty) {
              return (
                bookId: book.id,
                coverCand: null,
                metaCand: null,
                synCand: null,
              );
            }
            final coverCand = selectBestMetadataMatch(
              pool,
              title: book.title,
              author: book.author,
              requireCover: true,
            );
            final synCand = selectBestMetadataMatch(
              pool,
              title: book.title,
              author: book.author,
              requireSynopsis: true,
            );
            final metaCand = selectBestMetadataMatch(
              pool,
              title: book.title,
              author: book.author,
            );
            return (
              bookId: book.id,
              coverCand: coverCand,
              metaCand: metaCand,
              synCand: synCand,
            );
          } catch (_) {
            return (
              bookId: book.id,
              coverCand: null,
              metaCand: null,
              synCand: null,
            );
          }
        }),
      );

      for (final res in results) {
        done++;
        onProgress?.call(done, targets.length);

        final bestCover = res.coverCand;
        final bestSyn = res.synCand;
        final bestMeta = res.metaCand ?? res.coverCand ?? res.synCand;
        if (bestCover == null && bestMeta == null && bestSyn == null) continue;

        final idx = nextBooks.indexWhere((b) => b.id == res.bookId);
        if (idx == -1) continue;
        final cur = nextBooks[idx];

        final curMissingCover = !_hasUsableCover(cur);
        final curMissingSyn = !_hasRealBookSynopsis(cur.synopsis);

        final nextCover = curMissingCover && bestCover != null
            ? bestCover.coverUrl
            : cur.coverUrl;
        final synSource = bestSyn ??
            ((bestMeta != null && _hasRealBookSynopsis(bestMeta.synopsis))
                ? bestMeta
                : ((bestCover != null && _hasRealBookSynopsis(bestCover.synopsis))
                    ? bestCover
                    : null));
        final nextSyn = curMissingSyn && synSource != null
            ? synSource.synopsis
            : cur.synopsis;

        final genreSource = (bestMeta != null &&
                bestMeta.genres.isNotEmpty &&
                !(bestMeta.genres.length == 1 && bestMeta.genres.first == 'General'))
            ? bestMeta
            : bestCover;
        final nextGenres = (cur.genres.isEmpty ||
                    (cur.genres.length == 1 && cur.genres.first == 'General')) &&
                genreSource != null &&
                genreSource.genres.isNotEmpty
            ? genreSource.genres
            : cur.genres;

        final infoSource = bestMeta ?? bestCover!;
        final nextIsbn = cur.isbn.isEmpty
            ? (infoSource.isbn.isNotEmpty ? infoSource.isbn : (bestCover?.isbn ?? ''))
            : cur.isbn;
        final nextLang = cur.language.isEmpty
            ? (infoSource.language.isNotEmpty
                ? infoSource.language
                : (bestCover?.language ?? ''))
            : cur.language;
        final nextYear = infoSource.publicationYear > 1900 &&
                cur.publicationYear == DateTime.now().year
            ? infoSource.publicationYear
            : cur.publicationYear;

        final changed = nextCover != cur.coverUrl ||
            nextSyn != cur.synopsis ||
            nextGenres != cur.genres ||
            nextIsbn != cur.isbn ||
            nextLang != cur.language ||
            nextYear != cur.publicationYear;
        if (!changed) continue;

        nextBooks[idx] = cur.copyWith(
          coverUrl: nextCover,
          synopsis: nextSyn,
          genres: nextGenres,
          isbn: nextIsbn,
          language: nextLang,
          publicationYear: nextYear,
        );
        updatedCount++;
        batchUpdated = true;
      }

      if (batchUpdated) {
        _books = List<Book>.from(nextBooks);
        _saveBooks();
        notifyListeners();
      }
    }

    return (updated: updatedCount, checked: targets.length);
  }

  Future<void> clearAllData() async {
    _books = [];
    _customShelves = [];
    _quotes = [];
    _reviews = [];
    _sessions = [];
    _readestStats = {};
    _excludedWarnings = {};
    _annualGoal = 12;
    _showSocialPreview = false;
    _revealedSpoilers.clear();
    _previewActivity = SeedData.socialPreviewActivity();
    _previewBuddyReads = SeedData.socialPreviewBuddyReads();
    await _prefs?.remove(_kBooksKey);
    await _prefs?.remove(_kCustomShelvesKey);
    await _prefs?.remove(_kQuotesKey);
    await _prefs?.remove(_kReviewsKey);
    await _prefs?.remove(_kSessionsKey);
    await _prefs?.remove(_kReadestStatsKey);
    await _prefs?.remove(_kExcludedWarningsKey);
    await _prefs?.setInt(_kGoalKey, 12);
    await _prefs?.setBool(_kSocialPreviewKey, false);
    notifyListeners();
  }

  // Real computed stats (strictly 0 when empty!)
  Map<BookFormat, int> get formatBreakdown {
    final map = <BookFormat, int>{
      for (final f in BookFormat.values) f: 0,
    };
    for (final b in _books) {
      map[b.format] = (map[b.format] ?? 0) + 1;
    }
    return map;
  }

  Map<String, int> get moodBreakdown {
    final map = <String, int>{};
    for (final b in _books) {
      for (final m in b.moods) {
        map[m] = (map[m] ?? 0) + 1;
      }
    }
    final sorted = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(sorted.take(5));
  }

  Map<String, int> get genreBreakdown {
    final map = <String, int>{};
    for (final b in _books) {
      for (final g in b.genres) {
        map[g] = (map[g] ?? 0) + 1;
      }
    }
    final sorted = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(sorted.take(5));
  }

  int get totalPagesEquivalent =>
      _sessions.fold<int>(0, (sum, s) => sum + s.pagesEquivalent);

  int get totalAudioHours {
    final mins = _sessions
        .where((s) => s.format == BookFormat.audiobook)
        .fold<int>(0, (sum, s) => sum + s.minutesSpent);
    return (mins / 60).round();
  }
}

class FolioScope extends InheritedNotifier<FolioStore> {
  const FolioScope({
    super.key,
    required FolioStore store,
    required super.child,
  }) : super(notifier: store);

  static FolioStore of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<FolioScope>();
    assert(scope != null, 'FolioScope not found in widget tree');
    return scope!.notifier!;
  }
}
