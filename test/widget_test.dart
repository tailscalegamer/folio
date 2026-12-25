import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:folio/main.dart';
import 'package:folio/models/book.dart';
import 'package:folio/screens/library_screen.dart';
import 'package:folio/screens/wrapped_screen.dart';
import 'package:folio/services/book_api_service.dart';
import 'package:folio/services/bulk_isbn_import_service.dart';
import 'package:folio/services/composite_book_service.dart';
import 'package:folio/services/readest_import_service.dart';
import 'package:folio/services/update_service.dart';
import 'package:folio/state/folio_store.dart';
import 'package:folio/widgets/awraqio_splash_screen.dart';
import 'package:folio/widgets/folio_charts.dart';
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
  test('Awraqio starts completely empty and computes real stats from sessions',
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

    // Google Books API key & KoSync config stay local and are NEVER exported in JSON backups
    store.setGoogleBooksApiKey('SECRET_TEST_KEY_123');
    store.saveKosyncConfig(
      enabled: true,
      serverUrl: 'https://private-laptop.example.com',
      username: 'secret_user',
    );
    final backupJson = store.exportBackupJson();
    expect(backupJson, contains('"schemaVersion": 2'));
    expect(backupJson, isNot(contains('SECRET_TEST_KEY_123')));
    expect(backupJson, isNot(contains('private-laptop.example.com')));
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

  testWidgets('Awraqio splash screen renders and completes on tap',
      (WidgetTester tester) async {
    bool completed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: AwraqioSplashScreen(
          onComplete: () => completed = true,
        ),
      ),
    );
    expect(find.text('Awraqio'), findsOneWidget);
    expect(find.text('KEEP THE PAGES.'), findsOneWidget);
    expect(find.text('SHARE THE SHELF.'), findsOneWidget);

    final wordmark = tester.widget<Text>(find.text('Awraqio'));
    final tagline1 = tester.widget<Text>(find.text('KEEP THE PAGES.'));
    final tagline2 = tester.widget<Text>(find.text('SHARE THE SHELF.'));
    expect(wordmark.style?.decoration, TextDecoration.none);
    expect(tagline1.style?.decoration, TextDecoration.none);
    expect(tagline2.style?.decoration, TextDecoration.none);
    expect(
      find.ancestor(
        of: find.text('Awraqio'),
        matching: find.byType(Material),
      ),
      findsWidgets,
    );

    await tester.tap(find.byType(AwraqioSplashScreen));
    await tester.pump();
    expect(completed, isTrue);
  });

  testWidgets('Onboarding, empty states, Profile, and honest Social screen render',
      (WidgetTester tester) async {
    final store = FolioStore(metadataService: _FakeMetadataService());
    await tester.pumpWidget(FolioApp(store: store, showSplash: false));
    await tester.pumpAndSettle();

    // First launch shows Landing/Onboarding page
    expect(find.text('Awraqio'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);

    // Skip onboarding to enter fresh empty app
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    // Library starts empty
    expect(find.text('Your bookshelf is empty'), findsOneWidget);

    // Open Profile from avatar button
    await tester.tap(find.byTooltip('Profile').first);
    await tester.pumpAndSettle();
    expect(find.text('Profile'), findsOneWidget);
    final apisFinder = find.text('APIs and data');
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
    expect(find.text('0d streak'), findsOneWidget);

    // Social honestly shows no server connected yet, with opt-in preview switch
    await tester.tap(find.text('Social'));
    await tester.pumpAndSettle();
    expect(find.text('No server connected yet'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('Sample feed preview'), findsOneWidget);
  });

  test('Readest Obsidian Markdown parser respects finish threshold and deduplicates quotes',
      () async {
    const mdPartial = '''
---
title: "Piranesi"
author: "Susanna Clarke"
progress: 62%
readest_book_id: "hash_piranesi"
tags:
  - fantasy
---

## Chapter 1
> [!quote|yellow]
> The Beauty of the House is immeasurable; its Kindness infinite.
> Note: Opening line worth remembering.
''';
    const mdNearEnd = '''
---
title: "Dune"
author: "Frank Herbert"
progress: 96%
readest_book_id: "hash_dune"
---

## Appendix
> Fear is the mind-killer.
''';

    final p1 = ReadestImportService.parseObsidianMarkdown(mdPartial);
    final p2 = ReadestImportService.parseObsidianMarkdown(mdNearEnd);
    expect(p1, isNotNull);
    expect(p1!.quotes.length, 1);
    expect(p1.quotes.first.personalNote, contains('Opening line'));
    expect(p2, isNotNull);

    final store = FolioStore(metadataService: _FakeMetadataService());
    store.setAutoFinishThreshold(95);
    final r1 = await store.importReadestBundle(
      ReadestParseBundle(books: [p1, p2!]),
      sourceLabel: 'Obsidian',
    );
    expect(r1.booksCount, 2);
    expect(r1.quotesCount, 2);
    expect(store.bookById('readest_hash_piranesi')!.shelf, ShelfStatus.reading);
    expect(store.bookById('readest_hash_dune')!.shelf, ShelfStatus.finished);

    // Re-importing same notes should not duplicate quotes.
    final r2 = await store.importReadestBundle(
      ReadestParseBundle(books: [p1, p2]),
      sourceLabel: 'Obsidian',
    );
    expect(r2.quotesCount, 0);
    expect(store.quotes.length, 2);
  });

  test('Readest zip backup imports library, stats, and skips raw epub payload',
      () async {
    final archive = Archive();
    final libraryJson = jsonEncode([
      {
        'hash': 'bk_001',
        'title': 'The Left Hand of Darkness',
        'author': 'Ursula K. Le Guin',
        'progress': 0.98,
        'pageCount': 304,
      },
    ]);
    final statsJson = jsonEncode({
      'sessions': [
        {
          'bookHash': 'bk_001',
          'bookTitle': 'The Left Hand of Darkness',
          'date': '2026-12-20T20:00:00Z',
          'durationSeconds': 3600,
          'pagesRead': 48,
        },
      ],
    });
    final epubBytes = Uint8List.fromList([1, 2, 3, 4]);
    archive.addFile(ArchiveFile('Readest/library.json', libraryJson.length, utf8.encode(libraryJson)));
    archive.addFile(ArchiveFile('Readest/statistics.json', statsJson.length, utf8.encode(statsJson)));
    archive.addFile(ArchiveFile('Readest/books/bk_001/book.epub', epubBytes.length, epubBytes));

    final zipBytes = Uint8List.fromList(ZipEncoder().encode(archive));
    final parsed = ReadestImportService.parseReadestZip(zipBytes);
    expect(parsed.books.length, 1);
    expect(parsed.sessions.length, 1);
    expect(parsed.books.first.stats, isNotNull);
    expect(parsed.books.first.stats!.totalMinutes, 60);
    expect(parsed.books.first.stats!.totalPages, 48);

    final store = FolioStore(metadataService: _FakeMetadataService());
    final res = await store.importReadestBundle(parsed, sourceLabel: 'Readest backup');
    expect(res.success, isTrue);
    expect(store.readestStatsForBook('readest_bk_001')?.totalMinutes, 60);
    expect(store.bookById('readest_bk_001')?.shelf, ShelfStatus.finished);
  });

  test('UpdateService normalizes split-per-ABI versionCode and compares semver', () {
    // Flutter arm64-v8a adds +2000 to buildNumber (build 9 -> 2009, build 10 -> 2010).
    expect(UpdateService.normalizeBuildNumber(2009), 9);
    expect(UpdateService.normalizeBuildNumber(1009), 9);
    expect(UpdateService.normalizeBuildNumber(10), 10);

    const outdatedArm64 = AppUpdateInfo(
      installedVersion: '1.0.9',
      installedBuild: 9,
      latestVersion: '1.0.10',
      latestBuild: 10,
      releaseUrl: UpdateService.releasesPageUrl,
    );
    expect(outdatedArm64.hasUpdate, isTrue);

    const upToDate = AppUpdateInfo(
      installedVersion: '1.0.10',
      installedBuild: 10,
      latestVersion: '1.0.10',
      latestBuild: 10,
      releaseUrl: UpdateService.releasesPageUrl,
    );
    expect(upToDate.hasUpdate, isFalse);

    expect(UpdateService.compareSemver('1.0.10', '1.0.9'), greaterThan(0));
    expect(UpdateService.compareSemver('1.0.9', '1.0.10'), lessThan(0));
    expect(UpdateService.compareSemver('v1.0.10', '1.0.10'), 0);
  });

  test('Obsidian parser strips web.readest.com annotation links and dates', () {
    const md = '''
---
title: "The Death of Ivan Ilyich"
author: "Leo Tolstoy"
readest_book_id: "b12bc56cd61d40928f710f3dfa799295"
progress: 40%
---

## Chapter 4
> [!quote|yellow]
> [The Death of Ivan Ilyich](https://web.readest.com/o/book/b12bc56cd61d40928f710f3dfa799295/annotation/6clvqq3?cfi=epubcfi%28%2F6%2F44%2F4%2F72%2C%2F1%3A1050%2C%2F1%3A1197%29) · 2026-12-22 dreadful, terrible act of his dying, he saw, was reduced by all those around him to the level of an accidental unpleasantness, partly an indecency
''';
    final parsed = ReadestImportService.parseObsidianMarkdown(md);
    expect(parsed, isNotNull);
    expect(parsed!.quotes.length, 1);
    final q = parsed.quotes.first;
    expect(q.text, isNot(contains('http')));
    expect(q.text, isNot(contains('web.readest.com')));
    expect(q.text, isNot(contains('2026-12-22')));
    expect(
      q.text,
      'dreadful, terrible act of his dying, he saw, was reduced by all those around him to the level of an accidental unpleasantness, partly an indecency',
    );
    expect(q.createdAt, DateTime(2026, 12, 22));
  });

  test('Readest books+events statistics.json aggregates sessions and skips empty-author files', () async {
    final raw = jsonEncode({
      'books': [
        {
          'bookMd5': 'md5_run',
          'title': 'The Perfect Run',
          'authors': 'Maxime J. Durand (Void Herald)',
        },
        {
          'bookMd5': 'md5_scratch',
          'title': 'DEPLOY_STEPS',
          'authors': '',
        },
      ],
      'events': [
        {'bookMd5': 'md5_run', 'page': 10, 'startTime': 1782293583, 'duration': 600, 'totalPages': 500},
        {'bookMd5': 'md5_run', 'page': 11, 'startTime': 1782294183, 'duration': 600, 'totalPages': 500},
        {'bookMd5': 'md5_run', 'page': 250, 'startTime': 1782379983, 'duration': 1800, 'totalPages': 500},
        {'bookMd5': 'md5_scratch', 'page': 1, 'startTime': 1782293583, 'duration': 120, 'totalPages': 3},
      ],
    });

    final bundle = ReadestImportService.parseReadestStatisticsJson(raw);
    expect(bundle.books.length, 1);
    expect(bundle.books.first.title, 'The Perfect Run');
    expect(bundle.books.first.stats?.totalMinutes, 50);
    expect(bundle.books.first.stats?.totalPages, 3);
    expect(bundle.books.first.stats?.sessionsCount, 2);
    expect(bundle.books.first.progressFraction, closeTo(0.5, 0.01));
    expect(ReadestImportService.cleanTitleForSearch('The Perfect Run (Unabridged Penguin)'), 'The Perfect Run');

    final store = FolioStore(metadataService: _FakeMetadataService());
    await store.importReadestBundle(bundle, sourceLabel: 'Readest statistics');
    expect(store.libraryBooks.length, 1);
    expect(store.booksNeedingMetadataCount, 1);
    expect(store.readestStatsForBook('readest_md5_run')?.totalMinutes, 50);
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

  testWidgets('MonthlyBarChart moves selection and readout when another month is tapped',
      (WidgetTester tester) async {
    int? lastSelected;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: MonthlyBarChart(
              values: const [0, 0, 0, 0, 0, 240, 120, 0, 0, 300, 1200, 80],
              onMonthSelected: (idx) => lastSelected = idx,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Defaults to November peak month.
    expect(find.text('Nov'), findsOneWidget);
    expect(find.text('1200 pages eq.'), findsOneWidget);
    expect(find.text('Peak month'), findsOneWidget);

    // Tap June (index 5) column via its semantic label.
    await tester.tap(find.bySemanticsLabel('Jun: 240 pages eq.'));
    await tester.pumpAndSettle();

    expect(lastSelected, 5);
    expect(find.text('Jun'), findsOneWidget);
    expect(find.text('240 pages eq.'), findsOneWidget);
    expect(find.text('Peak: Nov (1200)'), findsOneWidget);
  });

  test('enrichLibraryMetadata picks best-fit title+author cover and merges synopsis',
      () async {
    expect(FolioStore.cleanAuthorForSearch('Tolstoy, Leo'), 'Leo Tolstoy');
    expect(
      FolioStore.cleanAuthorForSearch('Maxime J. Durand (Void Herald)'),
      'Maxime J. Durand',
    );

    final store = FolioStore(metadataService: _EnrichFakeService());
    final bundle = ReadestParseBundle(
      books: [
        const ParsedReadestBook(
          externalId: 'readest_ivan',
          title: 'The Death of Ivan Ilyich and Other Stories (Pevear Translation)',
          author: 'Tolstoy, Leo',
          progressFraction: 0.17,
          source: 'Readest Backup',
        ),
      ],
    );
    await store.importReadestBundle(bundle, sourceLabel: 'Readest Backup');
    expect(store.bookById('readest_ivan')!.coverUrl, isNull);

    final res = await store.enrichLibraryMetadata();
    expect(res.checked, 1);
    expect(res.updated, 1);

    final updated = store.bookById('readest_ivan')!;
    expect(updated.coverUrl, 'https://covers.openlibrary.org/b/id/99999-M.jpg');
    expect(updated.synopsis, contains('Ivan Ilyich Golovin'));
  });

  test('Obsidian note with empty # Highlights imports book progress with zero quotes',
      () {
    const emptyHighlightsMd = '''
---
title: "The Death of Ivan Ilyich and Other Stories (Richard Pevear & Larissa Volokhonsky Translation)"
author: "Leo Tolstoy"
cover: "[[b12bc56cd61d40928f710f3dfa799295.png]]"
progress: 17
readest_book_id: b12bc56cd61d40928f710f3dfa799295
tags:
  - readest
---

# Highlights
''';
    final parsed = ReadestImportService.parseObsidianMarkdown(emptyHighlightsMd);
    expect(parsed, isNotNull);
    expect(parsed!.title, contains('The Death of Ivan Ilyich'));
    expect(parsed.author, 'Leo Tolstoy');
    expect(parsed.progressFraction, closeTo(0.17, 0.001));
    expect(parsed.coverUrl, isNull);
    expect(parsed.quotes, isEmpty);
  });

  test('BulkIsbnImportService parses TXT, CSV, and Goodreads exports cleanly', () {
    const txt = '''
# My reading list
978-0-14-143951-8 finished
9781234567890, reading, Classics
9781234567890, tbr
invalid_row
''';
    final rTxt = BulkIsbnImportService.parseText(txt);
    expect(rTxt.entries.length, 2);
    expect(rTxt.duplicateCount, 1);
    expect(rTxt.skippedCount, 1);
    expect(rTxt.entries[0].isbn, '9780141439518');
    expect(rTxt.entries[0].status, ShelfStatus.finished);
    expect(rTxt.entries[1].status, ShelfStatus.reading);
    expect(rTxt.entries[1].collections, contains('Classics'));

    const goodreadsCsv = '''
Title,Author,ISBN,ISBN13,Exclusive Shelf,Bookshelves
"The Shadow, Vol. 1","Carlos Ruiz",="123456789X",="9781234567890",currently-reading,"islamic-history, favorites"
"Sirate Khatamul Ambiya","Mufti Shafi",="",="9789840000001",read,"seerah"
''';
    final rCsv = BulkIsbnImportService.parseText(goodreadsCsv);
    expect(rCsv.entries.length, 2);
    expect(rCsv.entries[0].isbn, '9781234567890');
    expect(rCsv.entries[0].status, ShelfStatus.reading);
    expect(rCsv.entries[0].title, 'The Shadow, Vol. 1');
    expect(rCsv.entries[0].collections, containsAll(['islamic-history', 'favorites']));
    expect(rCsv.entries[1].status, ShelfStatus.finished);
  });

  test('Custom shelves, bulk status moves, bulk delete, and backup round-trip work',
      () async {
    final store = FolioStore(metadataService: _FakeMetadataService());
    store.createShelf('Islamic Classics');
    expect(store.customLists, contains('Islamic Classics'));
    expect(store.bookCountInShelf('Islamic Classics'), 0);

    store.addCustomBook(
      title: 'Book One',
      author: 'Author A',
      isbn: '',
      format: BookFormat.physical,
      totalUnits: 200,
    );
    store.addCustomBook(
      title: 'Book Two',
      author: 'Author B',
      isbn: '',
      format: BookFormat.ebook,
      totalUnits: 300,
    );
    final ids = store.libraryBooks.map((b) => b.id).toList();
    expect(store.addBooksToShelf(ids, 'Islamic Classics'), 2);
    expect(store.bookCountInShelf('Islamic Classics'), 2);

    expect(store.renameShelf('Islamic Classics', 'Seerah & History'), isTrue);
    expect(store.customLists, contains('Seerah & History'));
    expect(store.customLists, isNot(contains('Islamic Classics')));
    expect(store.bookCountInShelf('Seerah & History'), 2);

    expect(store.moveBooksToStatus(ids, ShelfStatus.finished), 2);
    expect(store.finishedCountThisYear, 2);

    // Backup round-trip keeps custom shelves (including empty ones).
    store.createShelf('Empty Shelf');
    final backup = store.exportBackupJson();
    await store.clearAllData();
    expect(store.customLists, isEmpty);
    await store.importBackupJson(backup, merge: false);
    expect(store.customLists, containsAll(['Empty Shelf', 'Seerah & History']));

    // Deleting a shelf keeps books intact.
    store.deleteShelf('Seerah & History');
    expect(store.customLists, isNot(contains('Seerah & History')));
    expect(store.libraryBooks.length, 2);

    // Bulk delete removes all selected books.
    expect(store.removeBooksFromLibrary(ids), 2);
    expect(store.libraryBooks, isEmpty);
  });

  test('bulkAddByIsbn imports fetched books, CSV-title fallbacks, and reports misses',
      () async {
    final store = FolioStore(metadataService: _FakeMetadataService());
    final summary = await store.bulkAddByIsbn(
      const [
        BulkIsbnEntry(isbn: '9781234567890', status: ShelfStatus.finished),
        BulkIsbnEntry(
          isbn: '9780000000001',
          status: ShelfStatus.reading,
          title: 'Local Bangla Book',
          author: 'Bangla Author',
        ),
        BulkIsbnEntry(isbn: '9789999999999'),
      ],
      targetCollection: 'Imported Batch',
    );
    expect(summary.added, 2);
    expect(summary.notFoundIsbns, ['9789999999999']);
    expect(store.libraryBooks.length, 2);
    expect(store.customLists, contains('Imported Batch'));
    expect(store.bookCountInShelf('Imported Batch'), 2);
    final shadow = store.libraryBooks.firstWhere((b) => b.isbn == '9781234567890');
    expect(shadow.shelf, ShelfStatus.finished);
    final local = store.libraryBooks.firstWhere((b) => b.isbn == '9780000000001');
    expect(local.title, 'Local Bangla Book');
    expect(local.shelf, ShelfStatus.reading);
  });

  testWidgets('Redesigned WrappedScreen renders multi-slide real year summary',
      (WidgetTester tester) async {
    final store = FolioStore(metadataService: _FakeMetadataService());
    store.addCustomBook(
      title: 'The Sealed Nectar',
      author: 'Safiur Rahman Mubarakpuri',
      isbn: '',
      format: BookFormat.physical,
      totalUnits: 580,
      shelf: ShelfStatus.finished,
      genres: const ['Seerah'],
    );
    store.createShelf('Ramadan Reads');
    store.addBooksToShelf([store.libraryBooks.first.id], 'Ramadan Reads');

    await tester.pumpWidget(
      FolioScope(
        store: store,
        child: const MaterialApp(home: WrappedScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('AWRAQIO WRAPPED'), findsOneWidget);
    expect(find.textContaining('1 book'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Time spent reading'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Your peak month'), findsOneWidget);
  });

  test('userDefinedShelves excludes imported Readest tags across backup round-trip',
      () async {
    final store = FolioStore(metadataService: _FakeMetadataService());
    store.createShelf('Ramadan Reads');
    await store.importReadestBundle(
      const ReadestParseBundle(
        books: [
          ParsedReadestBook(
            externalId: 'readest_tolstoy',
            title: 'The Death of Ivan Ilyich',
            author: 'Leo Tolstoy',
            progressFraction: 0.25,
            tags: ['readest', 'imported-tag'],
            source: 'Readest Obsidian',
          ),
        ],
      ),
      sourceLabel: 'Obsidian',
    );

    expect(store.userDefinedShelves, ['Ramadan Reads']);
    expect(store.userDefinedShelves, isNot(contains('readest')));
    expect(store.userDefinedShelves, isNot(contains('imported-tag')));

    final backup = store.exportBackupJson();
    await store.clearAllData();
    await store.importBackupJson(backup, merge: false);
    expect(store.userDefinedShelves, ['Ramadan Reads']);
  });

  testWidgets('Library header replaces scan with user-defined Shelves and adds live Search',
      (WidgetTester tester) async {
    final store = FolioStore(metadataService: _FakeMetadataService());
    store.createShelf('Ramadan Reads');
    store.addCustomBook(
      title: 'The Death of Ivan Ilyich',
      author: 'Leo Tolstoy',
      isbn: '',
      format: BookFormat.ebook,
      totalUnits: 120,
      shelf: ShelfStatus.tbr,
    );
    final ivan = store.libraryBooks
        .firstWhere((b) => b.title == 'The Death of Ivan Ilyich');
    store.updateBook(ivan.copyWith(customLists: const ['readest', 'imported-tag']));

    store.addCustomBook(
      title: 'The Sealed Nectar',
      author: 'Safiur Rahman Mubarakpuri',
      isbn: '',
      format: BookFormat.physical,
      totalUnits: 580,
      shelf: ShelfStatus.tbr,
    );
    final nectarId = store.libraryBooks
        .firstWhere((b) => b.title == 'The Sealed Nectar')
        .id;
    expect(nectarId, isNot(ivan.id));
    store.addBooksToShelf([nectarId], 'Ramadan Reads');

    await tester.pumpWidget(
      FolioScope(
        store: store,
        child: const MaterialApp(home: LibraryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Scan button is gone beside Profile; Search and Shelves are present.
    expect(find.byTooltip('Add or scan ISBN'), findsNothing);
    expect(find.byTooltip('Search library'), findsOneWidget);
    expect(find.byTooltip('Shelves'), findsOneWidget);

    // Open Shelves sheet: shows only user-defined shelf, never 'readest'.
    await tester.tap(find.byTooltip('Shelves'));
    await tester.pumpAndSettle();
    expect(find.text('Ramadan Reads'), findsOneWidget);
    expect(find.text('readest'), findsNothing);
    expect(find.text('imported-tag'), findsNothing);
    await tester.tap(find.text('Ramadan Reads'));
    await tester.pumpAndSettle();

    // Filtered down to only the book in 'Ramadan Reads'.
    expect(find.text('Safiur Rahman Mubarakpuri'), findsWidgets);
    expect(find.text('Leo Tolstoy'), findsNothing);

    // Clear shelf filter chip and test inline Search.
    await tester.tap(find.byIcon(Icons.close_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text('Leo Tolstoy'), findsWidgets);

    await tester.tap(find.byTooltip('Search library'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'tolstoy');
    await tester.pumpAndSettle();
    expect(find.text('Leo Tolstoy'), findsWidgets);
    expect(find.text('Safiur Rahman Mubarakpuri'), findsNothing);
  });

  test('moveBooksToFormat and sort metric helpers work cleanly', () {
    final store = FolioStore(metadataService: _FakeMetadataService());
    store.addCustomBook(
      title: 'Alpha Book',
      author: 'Author A',
      isbn: '',
      format: BookFormat.physical,
      totalUnits: 200,
    );
    store.addCustomBook(
      title: 'Beta Book',
      author: 'Author B',
      isbn: '',
      format: BookFormat.ebook,
      totalUnits: 250,
    );
    final ids = store.libraryBooks.map((b) => b.id).toList();
    expect(store.moveBooksToFormat(ids, BookFormat.audiobook), 2);
    for (final b in store.libraryBooks) {
      expect(b.format, BookFormat.audiobook);
    }

    // Logging progress records session minutes and latest activity date.
    store.updateProgress(ids.first, currentUnit: 60);
    expect(store.readingMinutesForBook(ids.first), greaterThan(0));
    expect(store.latestActivityDateForBook(ids.first), isNotNull);
  });

  testWidgets('Library Sort & filter supports both orders and multi-select Format',
      (WidgetTester tester) async {
    final store = FolioStore(metadataService: _FakeMetadataService());
    store.addCustomBook(
      title: 'Zebra Story',
      author: 'Author Z',
      isbn: '',
      format: BookFormat.physical,
      totalUnits: 200,
      shelf: ShelfStatus.tbr,
    );
    store.addCustomBook(
      title: 'Apple Story',
      author: 'Author A',
      isbn: '',
      format: BookFormat.ebook,
      totalUnits: 180,
      shelf: ShelfStatus.tbr,
    );
    final apple =
        store.libraryBooks.firstWhere((b) => b.title == 'Apple Story');
    final zebra =
        store.libraryBooks.firstWhere((b) => b.title == 'Zebra Story');
    store.setBookRating(apple.id, 4.5);
    store.setBookRating(zebra.id, 2.5);

    await tester.pumpWidget(
      FolioScope(
        store: store,
        child: const MaterialApp(home: LibraryScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // Open Sort & filter sheet, pick Name -> A -> Z, then flip to Z -> A.
    await tester.tap(find.text('Sort & filter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Name'));
    await tester.pumpAndSettle();
    expect(find.text('A → Z'), findsOneWidget);
    expect(find.text('Z → A'), findsOneWidget);

    await tester.tap(find.text('Z → A'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('4+ ★'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('4+ ★'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Done'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // Rating filter hides 2.5-star Zebra Story.
    expect(find.text('Author A'), findsWidgets);
    expect(find.text('Author Z'), findsNothing);

    // Enter multi-select mode and verify Format sits beside Status.
    await tester.tap(find.byTooltip('Select books'));
    await tester.pumpAndSettle();
    expect(find.text('Status'), findsOneWidget);
    expect(find.text('Format'), findsOneWidget);
    expect(find.text('Shelf'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);

    await tester.tap(find.text('Select all'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Format'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Audiobook'));
    await tester.pumpAndSettle();

    expect(store.bookById(apple.id)!.format, BookFormat.audiobook);
  });
}

class _EnrichFakeService implements BookMetadataService {
  @override
  String get providerName => 'Fake Enrich';

  @override
  String get coversProviderName => 'Fake Covers';

  @override
  Future<Book?> fetchByIsbn(String isbn) async => null;

  @override
  Future<List<Book>> searchBooks(
    String query, {
    int limit = 16,
    String? languageCode,
    SearchMode mode = SearchMode.books,
  }) async {
    return const [
      Book(
        id: 'ol_exact_no_cover',
        title: 'The Death of Ivan Ilyich and Other Stories',
        author: 'Leo Tolstoy',
        isbn: '',
        format: BookFormat.physical,
        shelf: ShelfStatus.tbr,
        totalUnits: 320,
        currentUnit: 0,
        genres: ['Classics'],
        moods: [],
        tropes: [],
        contentWarnings: [],
        pace: ReadingPace.medium,
        publicationYear: 1886,
        synopsis:
            'A masterpiece about Ivan Ilyich Golovin confronting mortality and truth.',
        coverPrimaryHex: 0xFF2B5243,
        coverAccentHex: 0xFFE5C896,
        coverMotif: CoverMotif.arch,
        sourceProvider: 'Open Library',
      ),
      Book(
        id: 'ol_covered_match',
        title: 'The Death of Ivan Ilyich',
        author: 'Leo Tolstoy',
        isbn: '9780307951335',
        format: BookFormat.physical,
        shelf: ShelfStatus.tbr,
        totalUnits: 290,
        currentUnit: 0,
        genres: ['Classics'],
        moods: [],
        tropes: [],
        contentWarnings: [],
        pace: ReadingPace.medium,
        publicationYear: 1886,
        synopsis: 'Fetched live from Open Library.',
        coverPrimaryHex: 0xFF3E4A6D,
        coverAccentHex: 0xFFD9C3A3,
        coverMotif: CoverMotif.orbit,
        coverUrl: 'https://covers.openlibrary.org/b/id/99999-M.jpg',
        sourceProvider: 'Open Library',
      ),
      Book(
        id: 'ol_unrelated',
        title: 'Modern Gardening Stories',
        author: 'Someone Else',
        isbn: '9780000000000',
        format: BookFormat.physical,
        shelf: ShelfStatus.tbr,
        totalUnits: 200,
        currentUnit: 0,
        genres: ['Gardening'],
        moods: [],
        tropes: [],
        contentWarnings: [],
        pace: ReadingPace.medium,
        publicationYear: 2020,
        synopsis: 'Tips for backyard tomatoes.',
        coverPrimaryHex: 0xFF354F5E,
        coverAccentHex: 0xFFCAD2C5,
        coverMotif: CoverMotif.arch,
        coverUrl: 'https://covers.openlibrary.org/b/id/11111-M.jpg',
        sourceProvider: 'Open Library',
      ),
    ];
  }
}
