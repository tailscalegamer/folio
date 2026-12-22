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
              kicker: 'FOLIO WRAPPED · $year',
              headline: 'Your story\nhasn’t started\nyet.',
              body:
                  'Add a book and log your first reading session. Once you read, Folio builds this Year-in-Review strictly from your real progress.',
              bg: const [Color(0xFF234236), Color(0xFF142820)],
              accent: const Color(0xFFE5B55C),
            ),
          ]
        : <_WrappedSlideData>[
            _WrappedSlideData(
              kicker: 'FOLIO WRAPPED · $year',
              headline:
                  '${store.finishedCountThisYear} ${store.finishedCountThisYear == 1 ? 'Book' : 'Books'}.\nReal Progress.',
              body:
                  'You logged ${store.totalPagesEquivalent} page-equivalents and ${store.totalAudioHours} audiobook hours so far.',
              bg: const [Color(0xFF234236), Color(0xFF142820)],
              accent: const Color(0xFFE5B55C),
            ),
            if (longest != null)
              _WrappedSlideData(
                kicker: 'LONGEST FINISHED READ',
                headline: longest.title,
                body: '${longest.author} · ${longest.lengthSummary}.',
                bg: const [Color(0xFF2C3E55), Color(0xFF182433)],
                accent: const Color(0xFF9AC2B8),
                book: longest,
              ),
            _WrappedSlideData(
              kicker: 'HABIT & NOTES',
              headline: '${store.streakDays}-Day\nStreak',
              body:
                  '${store.quotes.length} saved quotes & notes${topGenre != null ? ' · Top genre: $topGenre' : ''}.',
              bg: const [Color(0xFF4A313D), Color(0xFF2B1A23)],
              accent: const Color(0xFFE5B55C),
            ),
          ];

    return Scaffold(
      backgroundColor: slides[_index.clamp(0, slides.length - 1)].bg.last,
      body: SafeArea(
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
                                  ? Colors.white
                                  : Colors.white.withValues(alpha: 0.25),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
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
                    padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
                    child: Container(
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(30),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: s.bg,
                        ),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.14),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            s.kicker,
                            style: TextStyle(
                              color: s.accent,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.8,
                            ),
                          ),
                          const SizedBox(height: 18),
                          if (s.book != null) ...[
                            Center(
                              child: BookCover(
                                book: s.book!,
                                width: 132,
                                height: 196,
                              ),
                            ),
                            const SizedBox(height: 22),
                          ],
                          Text(
                            s.headline,
                            style: FolioTheme.editorialSerif.copyWith(
                              color: const Color(0xFFFFF8EC),
                              fontSize: s.book != null ? 28 : 38,
                              fontWeight: FontWeight.w700,
                              height: 1.08,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            s.body,
                            style: TextStyle(
                              color: const Color(0xFFFFF8EC).withValues(alpha: 0.84),
                              fontSize: 15.5,
                              height: 1.5,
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
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 20),
              child: Row(
                children: [
                  Text(
                    slides.length == 1
                        ? 'Ready when you are'
                        : 'Swipe · ${_index + 1} / ${slides.length}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 12.5,
                    ),
                  ),
                  const Spacer(),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF1F1B17),
                    ),
                    onPressed: () {
                      if (_index < slides.length - 1) {
                        _pageController.nextPage(
                          duration: const Duration(milliseconds: 280),
                          curve: Curves.easeOutCubic,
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
    );
  }
}

class _WrappedSlideData {
  const _WrappedSlideData({
    required this.kicker,
    required this.headline,
    required this.body,
    required this.bg,
    required this.accent,
    this.book,
  });

  final String kicker;
  final String headline;
  final String body;
  final List<Color> bg;
  final Color accent;
  final Book? book;
}
