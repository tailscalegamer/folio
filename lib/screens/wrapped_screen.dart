import 'package:material_ui/material_ui.dart';

import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import '../widgets/book_cover.dart';

class WrappedScreen extends StatefulWidget {
  const WrappedScreen({super.key});

  @override
  State<WrappedScreen> createState() => _WrappedScreenState();
}

class _WrappedScreenState extends State<WrappedScreen> {
  final _pageController = PageController();
  int _index = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = FolioScope.of(context);
    final year = DateTime.now().year;

    final finished = store.libraryBooks
        .where((b) => b.shelf == ShelfStatus.finished)
        .toList();
    finished.sort((a, b) => b.totalUnits.compareTo(a.totalUnits));
    final longest = finished.isNotEmpty ? finished.first : null;
    final topGenre = store.genreBreakdown.keys.isNotEmpty
        ? store.genreBreakdown.keys.first
        : null;

    final slides = (store.libraryBooks.isEmpty && store.sessions.isEmpty)
        ? <_WrappedSlideData>[
            _WrappedSlideData(
              kicker: 'Awraqio Wrapped · $year',
              headline: 'Your reading year\nhas not started yet',
              body:
                  'Add a book and log your first reading session. This summary updates strictly from your own records.',
              bg: const Color(0xFF1D352B),
              rule: const Color(0xFF79B39B),
            ),
          ]
        : <_WrappedSlideData>[
            _WrappedSlideData(
              kicker: 'Awraqio Wrapped · $year',
              headline:
                  '${store.finishedCountThisYear} ${store.finishedCountThisYear == 1 ? 'book' : 'books'}\nfinished so far',
              body:
                  'You logged ${store.totalPagesEquivalent} page-equivalents and ${store.totalAudioHours} audiobook hours.',
              bg: const Color(0xFF1D352B),
              rule: const Color(0xFF79B39B),
            ),
            if (longest != null)
              _WrappedSlideData(
                kicker: 'Longest finished read',
                headline: longest.title,
                body: '${longest.author} · ${longest.lengthSummary}',
                bg: const Color(0xFF1B1A18),
                rule: const Color(0xFFB7B2A8),
                book: longest,
              ),
            _WrappedSlideData(
              kicker: 'Habit and notes',
              headline: '${store.streakDays}-day streak',
              body:
                  '${store.quotes.length} saved quotes${topGenre != null ? ' · Top genre: $topGenre' : ''}',
              bg: const Color(0xFF28343E),
              rule: const Color(0xFF8AA8BD),
            ),
          ];

    final current = slides[_index.clamp(0, slides.length - 1)];

    return Scaffold(
      backgroundColor: const Color(0xFF121211),
      body: SafeArea(
        child: FolioPageFrame(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: List.generate(slides.length, (i) {
                          return Expanded(
                            child: Container(
                              height: 3,
                              margin: const EdgeInsets.symmetric(horizontal: 2),
                              decoration: BoxDecoration(
                                color: i <= _index
                                    ? const Color(0xFFEFEDE7)
                                    : const Color(0x38EFEDE7),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Close Wrapped',
                      icon: const Icon(Icons.close_rounded, color: Color(0xFFEFEDE7)),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: slides.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (context, i) {
                    final s = slides[i];
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: s.bg,
                          borderRadius: BorderRadius.circular(FolioRadius.card),
                          border: Border.all(
                            color: const Color(0x24EFEDE7),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              s.kicker,
                              style: TextStyle(
                                color: s.rule,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                fontFeatures: FolioTheme.tabular,
                              ),
                            ),
                            const SizedBox(height: 16),
                            if (s.book != null) ...[
                              Center(
                                child: BookCover(
                                  book: s.book!,
                                  width: 128,
                                  height: 192,
                                ),
                              ),
                              const SizedBox(height: 24),
                            ],
                            Text(
                              s.headline,
                              style: FolioTheme.editorialSerif.copyWith(
                                color: const Color(0xFFEFEDE7),
                                fontSize: s.book != null ? 26 : 34,
                                fontWeight: FontWeight.w500,
                                height: 1.12,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              s.body,
                              style: TextStyle(
                                color: const Color(0xCCEFEDE7),
                                fontSize: 15,
                                fontWeight: FontWeight.w400,
                                height: 1.5,
                                fontFeatures: FolioTheme.tabular,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                child: Row(
                  children: [
                    Text(
                      slides.length == 1
                          ? 'Ready when you are'
                          : '${_index + 1} / ${slides.length}',
                      style: FolioTheme.figureStyle(
                        color: const Color(0xB3EFEDE7),
                        size: 13,
                        weight: FontWeight.w400,
                      ),
                    ),
                    const Spacer(),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFEFEDE7),
                        foregroundColor: current.bg,
                      ),
                      onPressed: () {
                        if (_index < slides.length - 1) {
                          _pageController.nextPage(
                            duration: FolioMotion.duration(context, FolioMotion.normal),
                            curve: FolioMotion.curve,
                          );
                        } else {
                          Navigator.of(context).pop();
                        }
                      },
                      child: Text(_index < slides.length - 1 ? 'Next' : 'Done'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WrappedSlideData {
  const _WrappedSlideData({
    required this.kicker,
    required this.headline,
    required this.body,
    required this.bg,
    required this.rule,
    this.book,
  });

  final String kicker;
  final String headline;
  final String body;
  final Color bg;
  final Color rule;
  final Book? book;
}
