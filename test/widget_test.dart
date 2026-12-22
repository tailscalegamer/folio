import 'package:flutter_test/flutter_test.dart';
import 'package:folio/main.dart';
import 'package:folio/models/book.dart';
import 'package:folio/services/book_api_service.dart';
import 'package:folio/services/composite_book_service.dart';
import 'package:folio/state/folio_store.dart';
import 'package:material_ui/material_ui.dart';

class _FakeMetadataService implements BookMetadataService {
  @override
  String get providerName => 'Mock Open Library';

  @override
  String get coversProviderName => 'Mock Covers API';

  @override
  Future<Book?> fetchByIsbn(String isbn) async {
    if (isbn.contains('1234567890')) {
      return const Book(
        id: 'ol_isbn_9781234567890',
        title: 'The Shadow of the Wind',
        author: 'Carlos Ruiz Zafón',
        isbn: '9781234567890',
        format: BookFormat.physical,
        shelf: ShelfStatus.tbr,
        totalUnits: 487,
        currentUnit: 0,
        genres: ['Mystery'],
        moods: ['Atmospheric'],
        tropes: [],
        contentWarnings: [],
        pace: ReadingPace.medium,
        publicationYear: 2001,
        synopsis: 'A forgotten book in Barcelona.',
        coverPrimaryHex: 0xFF2B5243,
        coverAccentHex: 0xFFE5B55C,
        coverMotif: CoverMotif.arch,
        coverUrl: 'https://covers.openlibrary.org/b/isbn/9781234567890-M.jpg',
        inLibrary: false,
      );
    }
    return null;
  }

  @override
  Future<List<Book>> searchBooks(
    String query, {
    int limit = 16,
    String? languageCode,
    SearchMode mode = SearchMode.books,
  }) async =>
      const [];
}

void main() {
  test('Folio starts completely empty and computes real stats from sessions',
      () async {
    final store = FolioStore(metadataService: _FakeMetadataService());

    // Zero prefilled personal data
    expect(store.profile.onboardingCompleted, isFalse);
    expect(store.libraryBooks, isEmpty);
    expect(store.quotes, isEmpty);
    expect(store.reviews, isEmpty);
    expect(store.sessions, isEmpty);
    expect(store.finishedCountThisYear, 0);
    expect(store.streakDays, 0);
    expect(store.totalPagesEquivalent, 0);
    expect(store.totalAudioHours, 0);

    // Fetch via swappable API and add as Audiobook (custom format & length)
    final fetched = await store.lookupByIsbnOnline('9781234567890');
    expect(fetched, isNotNull);
    expect(fetched!.coverUrl, isNotNull);
    store.addToLibrary(
      fetched.id,
      shelf: ShelfStatus.reading,
      format: BookFormat.audiobook,
      totalUnits: 600,
      audioSpeed: 1.5,
    );
    expect(store.libraryBooks.length, 1);
    expect(store.libraryBooks.first.format, BookFormat.audiobook);
    expect(store.libraryBooks.first.totalUnits, 600);
    expect(store.libraryBooks.first.audioSpeed, 1.5);

    // Edit book properties freely (including multilingual title fields)
    store.updateBook(
      store.bookById(fetched.id)!.copyWith(
        title: 'The Shadow of the Wind (Unabridged)',
        language: 'bn',
        originalTitle: 'ছায়ার বাতাস',
        alternateTitles: const ['La Sombra del Viento'],
        genres: const ['Mystery', 'Historical Fiction'],
        moods: const ['Atmospheric', 'Dark'],
        customLists: const ['Favorites'],
      ),
    );
    expect(store.bookById(fetched.id)!.title, contains('Unabridged'));
    expect(store.bookById(fetched.id)!.language, 'bn');
    expect(store.bookById(fetched.id)!.originalTitle, 'ছায়ার বাতাস');
    expect(store.bookById(fetched.id)!.customLists, contains('Favorites'));

    // Logging real progress drives streak + pages + monthly stats
    store.updateProgress(fetched.id, currentUnit: 100);
    expect(store.streakDays, 1);
    expect(store.totalPagesEquivalent, 60);
    expect(store.sessions.length, 1);

    // Manual fallback book works without any API
    store.addCustomBook(
      title: 'Local Zine',
      author: 'Indie Author',
      isbn: '',
      format: BookFormat.comic,
      totalUnits: 10,
      shelf: ShelfStatus.finished,
    );
    expect(store.libraryBooks.length, 2);
    expect(store.finishedCountThisYear, 1);

    // Google Books API key stays local and is NEVER exported in JSON backups
    store.setGoogleBooksApiKey('SECRET_TEST_KEY_123');
    final backupJson = store.exportBackupJson();
    expect(backupJson, contains('"schemaVersion": 2'));
    expect(backupJson, isNot(contains('SECRET_TEST_KEY_123')));
    await store.clearAllData();
    expect(store.libraryBooks, isEmpty);
    expect(store.sessions, isEmpty);

    final restore = await store.importBackupJson(backupJson, merge: false);
    expect(restore.success, isTrue);
    expect(store.libraryBooks.length, 2);
    expect(store.finishedCountThisYear, 1);
    expect(store.bookById(fetched.id)!.format, BookFormat.audiobook);
    expect(store.bookById(fetched.id)!.originalTitle, 'ছায়ার বাতাস');
  });

  testWidgets('Onboarding, empty states, Profile, and honest Social screen render',
      (WidgetTester tester) async {
    final store = FolioStore(metadataService: _FakeMetadataService());
    await tester.pumpWidget(FolioApp(store: store));
    await tester.pumpAndSettle();

    // First launch shows Landing/Onboarding page
    expect(find.text('FOLIO'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);

    // Skip onboarding to enter fresh empty app
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    // Library starts empty
    expect(find.text('Your bookshelf is empty'), findsOneWidget);

    // Open Profile from avatar button
    await tester.tap(find.byTooltip('Profile & Settings').first);
    await tester.pumpAndSettle();
    expect(find.text('Profile'), findsOneWidget);
    final apisFinder = find.text('APIs & Data');
    await tester.scrollUntilVisible(
      apisFinder,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(apisFinder, findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Journal empty state
    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();
    expect(find.text('No highlights yet'), findsOneWidget);

    // Stats starts at real zeros
    await tester.tap(find.text('Stats'));
    await tester.pumpAndSettle();
    expect(find.text('0-Day Reading Streak'), findsOneWidget);

    // Social honestly shows no server connected yet, with opt-in preview switch
    await tester.tap(find.text('Social'));
    await tester.pumpAndSettle();
    expect(find.text('No server connected yet'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('Sample Feed Preview'), findsOneWidget);
  });

  test('CompositeBookService ranks exact cover matches first and merges duplicates', () {
    const gbIrrelevant = Book(
      id: 'gb_noise',
      title: 'Running Shoes Maintenance Guide',
      author: 'Someone Else',
      isbn: '',
      format: BookFormat.physical,
      shelf: ShelfStatus.tbr,
      totalUnits: 250,
      currentUnit: 0,
      genres: ['Sports'],
      moods: [],
      tropes: [],
      contentWarnings: [],
      pace: ReadingPace.medium,
      publicationYear: 2019,
      synopsis: 'Fetched live from Google Books.',
      coverPrimaryHex: 0xFF2B5243,
      coverAccentHex: 0xFFE5C896,
      coverMotif: CoverMotif.arch,
      sourceProvider: 'Google Books',
    );

    const gbDuplicateNoCover = Book(
      id: 'gb_dup',
      title: 'The Perfect Run',
      author: 'Maxime J. Durand',
      isbn: '9781000000001',
      format: BookFormat.physical,
      shelf: ShelfStatus.tbr,
      totalUnits: 250,
      currentUnit: 0,
      genres: ['General'],
      moods: [],
      tropes: [],
      contentWarnings: [],
      pace: ReadingPace.medium,
      publicationYear: 2021,
      synopsis: 'Ryan Quicksave Romano loops through New Rome with time powers.',
      coverPrimaryHex: 0xFF2B5243,
      coverAccentHex: 0xFFE5C896,
      coverMotif: CoverMotif.arch,
      sourceProvider: 'Google Books',
    );

    const olProperWithCover = Book(
      id: 'ol_exact',
      title: 'The Perfect Run',
      author: 'Maxime J. Durand',
      isbn: '9781000000001',
      format: BookFormat.physical,
      shelf: ShelfStatus.tbr,
      totalUnits: 520,
      currentUnit: 0,
      genres: ['Sci-Fi', 'Superhero'],
      moods: [],
      tropes: [],
      contentWarnings: [],
      pace: ReadingPace.fast,
      publicationYear: 2021,
      synopsis: 'Fetched live from Open Library.',
      coverPrimaryHex: 0xFF3E4A6D,
      coverAccentHex: 0xFFE9C46A,
      coverMotif: CoverMotif.orbit,
      coverUrl: 'https://covers.openlibrary.org/b/id/12345-M.jpg',
      communityRating: 4.6,
      ratingsCount: 950,
      sourceProvider: 'Open Library',
    );

    final ranked = CompositeBookService.mergeAndRank(
      const [gbIrrelevant, gbDuplicateNoCover, olProperWithCover],
      query: 'perfect run',
    );

    // Merged into 2 items, with "The Perfect Run" first
    expect(ranked.length, 2);
    expect(ranked.first.title, 'The Perfect Run');
    // Best fields kept from BOTH providers: Open Library cover/pages/rating + Google Books real synopsis
    expect(ranked.first.coverUrl, 'https://covers.openlibrary.org/b/id/12345-M.jpg');
    expect(ranked.first.totalUnits, 520);
    expect(ranked.first.synopsis, contains('Ryan Quicksave Romano'));
    expect(ranked.first.sourceProvider, contains('Open Library'));
    expect(ranked.first.sourceProvider, contains('Google Books'));
  });
}
