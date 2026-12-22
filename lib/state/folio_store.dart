import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/seed_data.dart';
import '../models/book.dart';
import '../services/backup_file_service.dart';
import '../services/book_api_service.dart';
import '../services/composite_book_service.dart';
import '../services/google_books_service.dart';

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

  SharedPreferences? _prefs;
  bool _loaded = false;

  /// Only books the user actually added to their library (persisted locally).
  List<Book> _books = [];
  /// Transient search/ISBN results from external APIs (not persisted until added).
  List<Book> _catalogCache = [];
  List<QuoteNote> _quotes = [];
  List<BookReview> _reviews = [];
  List<ReadingSession> _sessions = [];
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

  List<String> get customLists {
    final set = <String>{};
    for (final book in _books) {
      set.addAll(book.customLists);
    }
    return set.toList()..sort();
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
      'app': 'folio',
      'schemaVersion': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': {
        'darkMode': _darkMode,
        'annualGoal': _annualGoal,
        'excludedWarnings': _excludedWarnings.toList(),
      },
      'profile': _profile.toJson(),
      'books': _books.map((b) => b.toJson()).toList(),
      'quotes': _quotes.map((q) => q.toJson()).toList(),
      'reviews': _reviews.map((r) => r.toJson()).toList(),
      'sessions': _sessions.map((s) => s.toJson()).toList(),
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
      } else {
        _books = incomingBooks;
        _quotes = incomingQuotes;
        _reviews = incomingReviews;
        _sessions = incomingSessions;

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
        }
      }

      _saveBooks(updateSnapshot: false);
      _saveQuotes(updateSnapshot: false);
      _saveReviews(updateSnapshot: false);
      _saveSessions(updateSnapshot: false);
      _saveProfile(updateSnapshot: false);
      _prefs?.setBool(_kDarkModeKey, _darkMode);
      _prefs?.setInt(_kGoalKey, _annualGoal);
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
    _saveBooks();
    _saveQuotes();
    _saveReviews();
    _saveSessions();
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
    final id = 'manual_${DateTime.now().millisecondsSinceEpoch}';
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
          ? 'Added manually to your Folio library.'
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
        id: 's_${DateTime.now().millisecondsSinceEpoch}',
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
      id: 'q_${DateTime.now().millisecondsSinceEpoch}',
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
      id: 'r_${DateTime.now().millisecondsSinceEpoch}',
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
      id: 'm_${DateTime.now().millisecondsSinceEpoch}',
      authorName: _profile.displayName,
      text: trimmed,
      milestonePercent: br.myProgressPercent,
      timeLabel: 'Just now (local preview)',
      isMe: true,
    );
    _previewBuddyReads[idx] = br.copyWith(messages: [...br.messages, msg]);
    notifyListeners();
  }

  Future<void> clearAllData() async {
    _books = [];
    _quotes = [];
    _reviews = [];
    _sessions = [];
    _excludedWarnings = {};
    _annualGoal = 12;
    _showSocialPreview = false;
    _revealedSpoilers.clear();
    _previewActivity = SeedData.socialPreviewActivity();
    _previewBuddyReads = SeedData.socialPreviewBuddyReads();
    await _prefs?.remove(_kBooksKey);
    await _prefs?.remove(_kQuotesKey);
    await _prefs?.remove(_kReviewsKey);
    await _prefs?.remove(_kSessionsKey);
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
