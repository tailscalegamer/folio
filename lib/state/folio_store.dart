import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/seed_data.dart';
import '../models/book.dart';
import '../services/book_api_service.dart';

class FolioStore extends ChangeNotifier {
  FolioStore({BookMetadataService? metadataService})
      : _metadataService = metadataService ?? OpenLibraryService() {
    _books = SeedData.initialBooks();
    _quotes = SeedData.initialQuotes();
    _reviews = SeedData.initialReviews();
    _activity = SeedData.initialActivity();
    _buddyReads = SeedData.initialBuddyReads();
    _challenges = SeedData.initialChallenges();
    _dailyMinutes = SeedData.dailyMinutesHeatmap();
  }

  final BookMetadataService _metadataService;
  String get metadataProviderName => _metadataService.providerName;

  static const _kDarkModeKey = 'folio_dark_mode';
  static const _kGoalKey = 'folio_annual_goal';
  static const _kStreakKey = 'folio_streak_days';
  static const _kQuotesKey = 'folio_quotes_v1';
  static const _kBookOverridesKey = 'folio_book_overrides_v1';
  static const _kExcludedWarningsKey = 'folio_excluded_warnings_v1';

  SharedPreferences? _prefs;

  late List<Book> _books;
  late List<QuoteNote> _quotes;
  late List<BookReview> _reviews;
  late List<FriendActivity> _activity;
  late List<BuddyRead> _buddyReads;
  late List<ReadingChallenge> _challenges;
  late List<int> _dailyMinutes;

  bool _darkMode = false;
  int _annualGoal = 36;
  final int _completedThisYearBaseline = 24; // plus finished library books
  int _streakDays = 38;
  Set<String> _excludedWarnings = {};
  final Set<String> _revealedSpoilers = {};

  bool get darkMode => _darkMode;
  int get annualGoal => _annualGoal;
  int get streakDays => _streakDays;
  List<Book> get allBooks => List.unmodifiable(_books);
  List<Book> get libraryBooks =>
      _books.where((b) => b.inLibrary).toList(growable: false);
  List<Book> get discoverBooks =>
      _books.where((b) => !b.inLibrary).toList(growable: false);
  List<QuoteNote> get quotes => List.unmodifiable(_quotes);
  List<BookReview> get reviews => List.unmodifiable(_reviews);
  List<FriendActivity> get activity => List.unmodifiable(_activity);
  List<BuddyRead> get buddyReads => List.unmodifiable(_buddyReads);
  List<int> get dailyMinutes => List.unmodifiable(_dailyMinutes);
  Set<String> get excludedWarnings => Set.unmodifiable(_excludedWarnings);

  int get finishedCountThisYear {
    final finishedInLibrary =
        _books.where((b) => b.inLibrary && b.shelf == ShelfStatus.finished).length;
    return _completedThisYearBaseline + finishedInLibrary;
  }

  List<ReadingChallenge> get challenges {
    return _challenges.map((c) {
      if (c.id == 'c1') {
        return ReadingChallenge(
          id: c.id,
          title: c.title,
          subtitle: c.subtitle,
          completed: finishedCountThisYear,
          target: _annualGoal,
          accentHex: c.accentHex,
        );
      }
      return c;
    }).toList(growable: false);
  }

  List<String> get customLists {
    final set = <String>{};
    for (final book in libraryBooks) {
      set.addAll(book.customLists);
    }
    return set.toList()..sort();
  }

  Book? bookById(String id) {
    for (final b in _books) {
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
      _annualGoal = prefs.getInt(_kGoalKey) ?? 36;
      _streakDays = prefs.getInt(_kStreakKey) ?? 38;
      _excludedWarnings =
          (prefs.getStringList(_kExcludedWarningsKey) ?? const []).toSet();

      final quotesJson = prefs.getString(_kQuotesKey);
      if (quotesJson != null) {
        final decoded = jsonDecode(quotesJson) as List<dynamic>;
        _quotes = decoded
            .map((e) => QuoteNote.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      final overridesJson = prefs.getString(_kBookOverridesKey);
      if (overridesJson != null) {
        final decoded = jsonDecode(overridesJson) as Map<String, dynamic>;
        _books = _books.map((book) {
          final entry = decoded[book.id] as Map<String, dynamic>?;
          if (entry == null) return book;
          return book.copyWith(
            shelf: ShelfStatus.values[entry['shelf'] as int? ?? book.shelf.index],
            currentUnit: entry['currentUnit'] as int? ?? book.currentUnit,
            userRating: (entry['userRating'] as num?)?.toDouble(),
            audioSpeed: (entry['audioSpeed'] as num?)?.toDouble(),
            inLibrary: entry['inLibrary'] as bool? ?? book.inLibrary,
          );
        }).toList();
      }
      notifyListeners();
    } catch (_) {
      // Gracefully fall back to in-memory seed data if prefs are unavailable.
    }
  }

  void _saveOverrides() {
    final prefs = _prefs;
    if (prefs == null) return;
    final map = <String, dynamic>{};
    for (final b in _books) {
      map[b.id] = {
        'shelf': b.shelf.index,
        'currentUnit': b.currentUnit,
        'userRating': b.userRating,
        'audioSpeed': b.audioSpeed,
        'inLibrary': b.inLibrary,
      };
    }
    prefs.setString(_kBookOverridesKey, jsonEncode(map));
  }

  void _saveQuotes() {
    final prefs = _prefs;
    if (prefs == null) return;
    prefs.setString(
      _kQuotesKey,
      jsonEncode(_quotes.map((q) => q.toJson()).toList()),
    );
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

  void toggleExcludedWarning(String warning) {
    if (_excludedWarnings.contains(warning)) {
      _excludedWarnings.remove(warning);
    } else {
      _excludedWarnings.add(warning);
    }
    _prefs?.setStringList(_kExcludedWarningsKey, _excludedWarnings.toList());
    notifyListeners();
  }

  void addToLibrary(String bookId, {ShelfStatus shelf = ShelfStatus.tbr}) {
    final idx = _books.indexWhere((b) => b.id == bookId);
    if (idx == -1) return;
    _books[idx] = _books[idx].copyWith(inLibrary: true, shelf: shelf);
    _saveOverrides();
    notifyListeners();
  }

  void addCustomBook({
    required String title,
    required String author,
    required String isbn,
    required BookFormat format,
    required int totalUnits,
    ShelfStatus shelf = ShelfStatus.tbr,
    List<String> moods = const ['Reflective'],
    List<String> genres = const ['Fiction'],
  }) {
    final id = 'custom_${DateTime.now().millisecondsSinceEpoch}';
    final palette = [
      (0xFF2B5243, 0xFFE5C896),
      (0xFF8C3B2F, 0xFFF2CC8F),
      (0xFF3E4A6D, 0xFFD9C3A3),
      (0xFF4A313D, 0xFFE6CCB2),
      (0xFF354F5E, 0xFFCAD2C5),
    ];
    final choice = palette[_books.length % palette.length];
    final newBook = Book(
      id: id,
      title: title.trim(),
      author: author.trim(),
      isbn: isbn.trim().isEmpty ? '9780000000000' : isbn.trim(),
      format: format,
      shelf: shelf,
      totalUnits: totalUnits.clamp(1, 5000),
      currentUnit: shelf == ShelfStatus.finished ? totalUnits : 0,
      genres: genres,
      moods: moods,
      tropes: const [],
      contentWarnings: const [],
      pace: ReadingPace.medium,
      publicationYear: DateTime.now().year,
      synopsis: 'Added manually to your Folio library.',
      coverPrimaryHex: choice.$1,
      coverAccentHex: choice.$2,
      coverMotif: CoverMotif.values[_books.length % CoverMotif.values.length],
      inLibrary: true,
    );
    _books = [newBook, ..._books];
    notifyListeners();
  }

  Book? lookupByIsbn(String isbn) {
    final cleaned = isbn.replaceAll(RegExp(r'[^0-9Xx]'), '');
    for (final b in _books) {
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

  Future<List<Book>> searchOnline(String query) async {
    final remote = await _metadataService.searchBooks(query);
    for (final book in remote) {
      if (bookById(book.id) == null) {
        _books = [..._books, book];
      }
    }
    if (remote.isNotEmpty) notifyListeners();
    return remote;
  }

  void upsertExternalBook(Book book) {
    if (bookById(book.id) == null) {
      _books = [..._books, book];
      notifyListeners();
    }
  }

  void moveShelf(String bookId, ShelfStatus newShelf) {
    final idx = _books.indexWhere((b) => b.id == bookId);
    if (idx == -1) return;
    final b = _books[idx];
    int nextUnit = b.currentUnit;
    DateTime? finishedDate = b.finishedDate;
    if (newShelf == ShelfStatus.finished) {
      nextUnit = b.totalUnits;
      finishedDate = DateTime.now();
    } else if (newShelf == ShelfStatus.tbr) {
      nextUnit = 0;
    }
    _books[idx] = b.copyWith(
      shelf: newShelf,
      currentUnit: nextUnit,
      finishedDate: finishedDate,
      inLibrary: true,
    );
    _saveOverrides();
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
    final finished = clamped >= b.totalUnits;
    _books[idx] = b.copyWith(
      currentUnit: clamped,
      audioSpeed: audioSpeed ?? b.audioSpeed,
      shelf: finished
          ? ShelfStatus.finished
          : (b.shelf == ShelfStatus.tbr && clamped > 0
              ? ShelfStatus.reading
              : b.shelf),
      finishedDate: finished ? DateTime.now() : b.finishedDate,
    );
    // Keep buddy read progress synced if this book has one.
    final brIdx = _buddyReads.indexWhere((br) => br.bookId == bookId);
    if (brIdx != -1) {
      _buddyReads[brIdx] = _buddyReads[brIdx]
          .copyWith(myProgressPercent: _books[idx].progressPercent);
    }
    // Bump today's streak activity
    if (_dailyMinutes.isNotEmpty) {
      final last = _dailyMinutes.last;
      if (last == 0) _streakDays += 1;
      _dailyMinutes = [
        ..._dailyMinutes.sublist(0, _dailyMinutes.length - 1),
        (last + 15).clamp(0, 120),
      ];
    }
    _saveOverrides();
    notifyListeners();
  }

  void setBookRating(String bookId, double? rating) {
    final idx = _books.indexWhere((b) => b.id == bookId);
    if (idx == -1) return;
    _books[idx] = rating == null
        ? _books[idx].copyWith(clearRating: true)
        : _books[idx].copyWith(userRating: rating);
    _saveOverrides();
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
      reviewerName: 'You',
      reviewerHandle: '@you',
      rating: rating,
      body: body.trim(),
      moodTags: moodTags,
      createdAt: DateTime.now(),
      containsSpoilers: containsSpoilers,
      likes: 1,
    );
    _reviews = [review, ..._reviews];
    setBookRating(bookId, rating);
    _activity = [
      FriendActivity(
        id: 'a_${DateTime.now().millisecondsSinceEpoch}',
        userName: 'You',
        userInitials: 'ME',
        avatarHex: 0xFF2B5243,
        actionLabel: 'reviewed',
        bookId: bookId,
        timestampLabel: 'Just now',
        rating: rating,
        comment: body.trim(),
        containsSpoilers: containsSpoilers,
      ),
      ..._activity,
    ];
    notifyListeners();
  }

  void toggleLikeActivity(String activityId) {
    final idx = _activity.indexWhere((a) => a.id == activityId);
    if (idx == -1) return;
    final a = _activity[idx];
    final nextLiked = !a.likedByMe;
    _activity[idx] = a.copyWith(
      likedByMe: nextLiked,
      likes: a.likes + (nextLiked ? 1 : -1),
    );
    notifyListeners();
  }

  void sendBuddyMessage(String buddyReadId, String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final idx = _buddyReads.indexWhere((b) => b.id == buddyReadId);
    if (idx == -1) return;
    final br = _buddyReads[idx];
    final msg = BuddyMessage(
      id: 'm_${DateTime.now().millisecondsSinceEpoch}',
      authorName: 'You',
      text: trimmed,
      milestonePercent: br.myProgressPercent,
      timeLabel: 'Just now',
      isMe: true,
    );
    _buddyReads[idx] = br.copyWith(messages: [...br.messages, msg]);
    notifyListeners();
  }

  // Computed Stats helpers
  Map<BookFormat, int> get formatBreakdown {
    final map = <BookFormat, int>{
      for (final f in BookFormat.values) f: 0,
    };
    for (final b in libraryBooks) {
      map[b.format] = (map[b.format] ?? 0) + 1;
    }
    return map;
  }

  Map<String, int> get moodBreakdown {
    final map = <String, int>{};
    for (final b in libraryBooks) {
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
    for (final b in libraryBooks) {
      for (final g in b.genres) {
        map[g] = (map[g] ?? 0) + 1;
      }
    }
    final sorted = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(sorted.take(5));
  }

  int get totalPagesEquivalent {
    int pages = 11420; // baseline for the 24 earlier finished books
    for (final b in libraryBooks) {
      if (b.format == BookFormat.audiobook) {
        pages += (b.currentUnit * 0.6).round();
      } else if (b.format == BookFormat.comic) {
        pages += b.currentUnit * 18;
      } else {
        pages += b.currentUnit;
      }
    }
    return pages;
  }

  int get totalAudioHours {
    int mins = 4800; // baseline earlier audio listening
    for (final b in libraryBooks) {
      if (b.format == BookFormat.audiobook) {
        mins += b.currentUnit;
      }
    }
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
