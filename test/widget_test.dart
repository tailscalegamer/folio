import 'package:flutter_test/flutter_test.dart';
import 'package:folio/main.dart';
import 'package:folio/models/book.dart';
import 'package:folio/services/book_api_service.dart';
import 'package:folio/state/folio_store.dart';
import 'package:material_ui/material_ui.dart';

class _FakeMetadataService implements BookMetadataService {
  @override
  String get providerName => 'Mock Open Library';

  @override
  Future<Book?> fetchByIsbn(String isbn) async {
    if (isbn.contains('1234567890')) {
      return const Book(
        id: 'fake_isbn_book',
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
        inLibrary: false,
      );
    }
    return null;
  }

  @override
  Future<List<Book>> searchBooks(String query, {int limit = 12}) async =>
      const [];
}

void main() {
  test('FolioStore tracks format-aware progress, goals, quotes, and ISBN lookup',
      () async {
    final store = FolioStore(metadataService: _FakeMetadataService());

    // Audiobook speed-adjusted remaining time
    final audio = store.bookById('b2')!;
    expect(audio.format, BookFormat.audiobook);
    expect(audio.progressSummary, contains('1.25x'));

    // Update progress marks buddy read progress in sync
    store.updateProgress('b1', currentUnit: 200);
    expect(store.bookById('b1')!.currentUnit, 200);
    expect(store.buddyReads.first.myProgressPercent, store.bookById('b1')!.progressPercent);

    // Add quote
    final beforeQuotes = store.quotes.length;
    store.addQuote(
      bookId: 'b1',
      text: 'A test quote from the House.',
      locationLabel: 'p. 200',
    );
    expect(store.quotes.length, beforeQuotes + 1);

    // Swappable API lookup
    final remote = await store.lookupByIsbnOnline('9781234567890');
    expect(remote, isNotNull);
    expect(remote!.title, 'The Shadow of the Wind');
    expect(store.bookById('fake_isbn_book'), isNotNull);

    // Goal update
    store.setAnnualGoal(50);
    expect(store.annualGoal, 50);
  });

  testWidgets('Folio renders all 5 tabs and navigates to Book Detail',
      (WidgetTester tester) async {
    final store = FolioStore(metadataService: _FakeMetadataService());
    await tester.pumpWidget(FolioApp(store: store));
    await tester.pumpAndSettle();

    // Library tab renders
    expect(find.text('Folio'), findsOneWidget);
    expect(find.text('Currently Reading'), findsOneWidget);
    expect(find.text('Piranesi'), findsWidgets);

    // Navigate to Discover
    await tester.tap(find.text('Discover'));
    await tester.pumpAndSettle();
    expect(find.text('Recommended For You'), findsOneWidget);

    // Navigate to Journal
    await tester.tap(find.text('Journal'));
    await tester.pumpAndSettle();
    expect(find.text('New Quote'), findsOneWidget);

    // Navigate to Stats
    await tester.tap(find.text('Stats'));
    await tester.pumpAndSettle();
    expect(find.text('Reading Stats'), findsOneWidget);
    expect(find.text('Your 2026 Folio Wrapped'), findsOneWidget);

    // Navigate to Social & verify spoiler protection
    await tester.tap(find.text('Social'));
    await tester.pumpAndSettle();
    expect(find.text('Friends & Clubs'), findsOneWidget);
    final spoilerFinder = find.text('Spoiler hidden — tap to reveal');
    await tester.scrollUntilVisible(
      spoilerFinder,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(spoilerFinder, findsOneWidget);
    await tester.tap(spoilerFinder);
    await tester.pumpAndSettle();
    expect(find.textContaining('Sixteenth Person'), findsOneWidget);

    // Back to Library and open Book Detail
    await tester.tap(find.text('Library'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Piranesi').first);
    await tester.pumpAndSettle();
    expect(find.text('Synopsis'), findsOneWidget);
    expect(find.text('Update Progress'), findsOneWidget);
    expect(find.byIcon(Icons.trending_up_rounded), findsOneWidget);
  });
}
