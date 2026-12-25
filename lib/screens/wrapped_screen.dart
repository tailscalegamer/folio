import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import '../widgets/awraqio_logo.dart';
import '../widgets/book_cover.dart';
import '../widgets/star_rating.dart';

class WrappedScreen extends StatefulWidget {
  const WrappedScreen({super.key});

  @override
  State<WrappedScreen> createState() => _WrappedScreenState();
}

class _WrappedScreenState extends State<WrappedScreen> {
  final _pageController = PageController();
  int _index = 0;
  int? _selectedYear;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  static const _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const _monthShort = [
    'J',
    'F',
    'M',
    'A',
    'M',
    'J',
    'J',
    'A',
    'S',
    'O',
    'N',
    'D',
  ];

  void _goTo(int target, int total) {
    final next = target.clamp(0, total - 1);
    if (next == _index) return;
    _pageController.animateToPage(
      next,
      duration: FolioMotion.duration(context, FolioMotion.normal),
      curve: FolioMotion.curve,
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = FolioScope.of(context);
    final currentYear = DateTime.now().year;

    final availableYears = <int>{currentYear};
    for (final s in store.sessions) {
      availableYears.add(s.date.year);
    }
    for (final b in store.libraryBooks) {
      if (b.finishedDate != null) availableYears.add(b.finishedDate!.year);
    }
    final years = availableYears.toList()..sort((a, b) => b.compareTo(a));
    final year = (_selectedYear != null && years.contains(_selectedYear))
        ? _selectedYear!
        : currentYear;

    // Strictly real year-scoped metrics.
    final yearSessions =
        store.sessions.where((s) => s.date.year == year).toList();
    final yearFinished = store.libraryBooks
        .where(
          (b) =>
              b.shelf == ShelfStatus.finished &&
              (b.finishedDate == null
                  ? year == currentYear
                  : b.finishedDate!.year == year),
        )
        .toList();
    final sortedLongest = List<Book>.from(yearFinished)
      ..sort((a, b) => b.totalUnits.compareTo(a.totalUnits));
    final longest = sortedLongest.isNotEmpty ? sortedLongest.first : null;

    final monthlyPages = List<double>.filled(12, 0.0);
    final activeDays = <String>{};
    int yearMinutes = 0;
    int yearPagesEq = 0;
    int yearAudioMinutes = 0;
    for (final s in yearSessions) {
      monthlyPages[s.date.month - 1] += s.pagesEquivalent;
      activeDays.add('${s.date.year}-${s.date.month}-${s.date.day}');
      yearMinutes += s.minutesSpent;
      yearPagesEq += s.pagesEquivalent;
      if (s.format == BookFormat.audiobook) {
        yearAudioMinutes += s.minutesSpent;
      }
    }
    final maxMonthVal = monthlyPages.reduce(math.max);
    final peakMonthIdx = maxMonthVal > 0 ? monthlyPages.indexOf(maxMonthVal) : -1;

    final totalHours = (yearMinutes / 60).round();
    final audioHours = (yearAudioMinutes / 60).round();

    // Real top genres (skip placeholder 'General' when better tags exist).
    final genreCounts = <String, int>{};
    final authorCounts = <String, int>{};
    final formatCounts = <BookFormat, int>{};
    for (final b in (yearFinished.isNotEmpty ? yearFinished : store.libraryBooks)) {
      formatCounts[b.format] = (formatCounts[b.format] ?? 0) + 1;
      if (b.author.trim().isNotEmpty &&
          b.author.trim().toLowerCase() != 'unknown author') {
        authorCounts[b.author.trim()] =
            (authorCounts[b.author.trim()] ?? 0) + 1;
      }
      for (final g in b.genres) {
        final clean = g.trim();
        if (clean.isEmpty) continue;
        genreCounts[clean] = (genreCounts[clean] ?? 0) + 1;
      }
    }
    if (genreCounts.length > 1) genreCounts.remove('General');
    final topGenres = genreCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topAuthors = authorCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topGenre = topGenres.isNotEmpty ? topGenres.first.key : null;
    final topAuthor = topAuthors.isNotEmpty ? topAuthors.first.key : null;

    final topCollection = store.userDefinedShelves.isNotEmpty
        ? (List<String>.from(store.userDefinedShelves)
              ..sort((a, b) =>
                  store.bookCountInShelf(b).compareTo(store.bookCountInShelf(a))))
            .first
        : null;

    final yearQuotes =
        store.quotes.where((q) => q.createdAt.year == year).toList();
    final spotlightQuote = yearQuotes.isNotEmpty
        ? yearQuotes.first
        : (store.quotes.isNotEmpty ? store.quotes.first : null);
    final spotlightBook = spotlightQuote != null
        ? store.bookById(spotlightQuote.bookId)
        : null;

    final hasData = yearFinished.isNotEmpty ||
        yearSessions.isNotEmpty ||
        store.libraryBooks.isNotEmpty;

    final slides = <Widget>[
      if (!hasData)
        _EmptyWrappedSlide(year: year)
      else ...[
        _CoverIntroSlide(
          year: year,
          finishedCount: yearFinished.length,
          goal: store.annualGoal,
          totalLibrary: store.libraryBooks.length,
        ),
        _VolumeSlide(
          year: year,
          pagesEq: yearPagesEq,
          hours: totalHours,
          audioHours: audioHours,
          activeDays: activeDays.length,
          streakDays: store.streakDays,
        ),
        if (peakMonthIdx >= 0)
          _PeakMonthSlide(
            year: year,
            monthName: _monthNames[peakMonthIdx],
            peakPages: maxMonthVal.round(),
            monthlyPages: monthlyPages,
            shortLabels: _monthShort,
            peakIdx: peakMonthIdx,
          ),
        if (longest != null) _StandoutBookSlide(book: longest),
        _ReadingDnaSlide(
          topGenres: topGenres.take(4).map((e) => (e.key, e.value)).toList(),
          topAuthor: topAuthor,
          topAuthorCount: topAuthors.isNotEmpty ? topAuthors.first.value : 0,
          formatCounts: formatCounts,
          topCollection: topCollection,
          topCollectionCount: topCollection != null
              ? store.bookCountInShelf(topCollection)
              : 0,
        ),
        if (spotlightQuote != null)
          _QuoteSlide(
            totalQuotes: store.quotes.length,
            quote: spotlightQuote,
            bookTitle: spotlightBook?.title ?? 'Saved note',
            bookAuthor: spotlightBook?.author ?? '',
          ),
        _SummaryPosterSlide(
          year: year,
          finishedCount: yearFinished.length,
          pagesEq: yearPagesEq,
          hours: totalHours,
          streakDays: store.streakDays,
          peakMonth: peakMonthIdx >= 0 ? _monthNames[peakMonthIdx] : null,
          topGenre: topGenre,
          topAuthor: topAuthor,
          featuredBooks: sortedLongest.take(4).toList(),
          onCopyText: () {
            final summary = StringBuffer()
              ..writeln('Awraqio $year in reading')
              ..writeln('${yearFinished.length} books finished · $yearPagesEq pages eq.')
              ..writeln('${totalHours}h logged · ${activeDays.length} active days · ${store.streakDays}d streak');
            if (peakMonthIdx >= 0) {
              summary.writeln('Peak month: ${_monthNames[peakMonthIdx]} (${maxMonthVal.round()} pages eq.)');
            }
            if (topGenre != null) summary.writeln('Top genre: $topGenre');
            if (topAuthor != null) summary.writeln('Most read author: $topAuthor');
            if (longest != null) summary.writeln('Longest read: ${longest.title}');
            Clipboard.setData(ClipboardData(text: summary.toString().trim()));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Copied reading summary.')),
            );
          },
        ),
      ],
    ];

    final clampedIdx = _index.clamp(0, slides.length - 1);

    return Scaffold(
      backgroundColor: const Color(0xFF0F1110),
      body: SafeArea(
        child: FolioPageFrame(
          child: Column(
            children: [
              // Segmented progress + optional year switcher + close button
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
                child: Column(
                  children: [
                    Row(
                      children: List.generate(slides.length, (i) {
                        return Expanded(
                          child: AnimatedContainer(
                            duration: FolioMotion.duration(context, FolioMotion.fast),
                            height: 3,
                            margin: const EdgeInsets.symmetric(horizontal: 2),
                            decoration: BoxDecoration(
                              color: i <= clampedIdx
                                  ? const Color(0xFFEFEDE7)
                                  : const Color(0x33EFEDE7),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        if (years.length > 1)
                          Wrap(
                            spacing: 6,
                            children: years.take(4).map((y) {
                              final active = y == year;
                              return InkWell(
                                borderRadius: BorderRadius.circular(FolioRadius.pill),
                                onTap: () {
                                  setState(() {
                                    _selectedYear = y;
                                    _index = 0;
                                  });
                                  if (_pageController.hasClients) {
                                    _pageController.jumpToPage(0);
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: active
                                        ? const Color(0x28EFEDE7)
                                        : Colors.transparent,
                                    borderRadius:
                                        BorderRadius.circular(FolioRadius.pill),
                                  ),
                                  child: Text(
                                    '$y',
                                    style: FolioTheme.figureStyle(
                                      color: active
                                          ? const Color(0xFFEFEDE7)
                                          : const Color(0x99EFEDE7),
                                      size: 12.5,
                                      weight: active ? FontWeight.w500 : FontWeight.w400,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          )
                        else
                          Text(
                            'Awraqio · $year',
                            style: FolioTheme.figureStyle(
                              color: const Color(0xB3EFEDE7),
                              size: 13,
                              weight: FontWeight.w400,
                            ),
                          ),
                        const Spacer(),
                        IconButton(
                          tooltip: 'Close Wrapped',
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Color(0xFFEFEDE7),
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Story deck with tap-edge navigation
              Expanded(
                child: Stack(
                  children: [
                    PageView.builder(
                      controller: _pageController,
                      itemCount: slides.length,
                      onPageChanged: (i) => setState(() => _index = i),
                      itemBuilder: (context, i) => Padding(
                        padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
                        child: slides[i],
                      ),
                    ),
                    // Invisible subtle edge tap zones (do not block buttons inside last slide)
                    if (slides.length > 1 && clampedIdx < slides.length - 1) ...[
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        width: 56,
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTap: () => _goTo(clampedIdx - 1, slides.length),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        top: 0,
                        bottom: 0,
                        width: 56,
                        child: GestureDetector(
                          behavior: HitTestBehavior.translucent,
                          onTap: () => _goTo(clampedIdx + 1, slides.length),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // Bottom controls
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
                child: Row(
                  children: [
                    if (clampedIdx > 0)
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xCCEFEDE7),
                        ),
                        onPressed: () => _goTo(clampedIdx - 1, slides.length),
                        child: const Text('Back'),
                      )
                    else
                      Text(
                        slides.length == 1
                            ? 'Ready when you are'
                            : '${clampedIdx + 1} / ${slides.length}',
                        style: FolioTheme.figureStyle(
                          color: const Color(0x99EFEDE7),
                          size: 13,
                          weight: FontWeight.w400,
                        ),
                      ),
                    const Spacer(),
                    if (clampedIdx > 0 && slides.length > 1)
                      Padding(
                        padding: const EdgeInsets.only(right: 12),
                        child: Text(
                          '${clampedIdx + 1} / ${slides.length}',
                          style: FolioTheme.figureStyle(
                            color: const Color(0x88EFEDE7),
                            size: 12.5,
                            weight: FontWeight.w400,
                          ),
                        ),
                      ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFEFEDE7),
                        foregroundColor: const Color(0xFF162A22),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(FolioRadius.pill),
                        ),
                      ),
                      onPressed: () {
                        if (clampedIdx < slides.length - 1) {
                          _goTo(clampedIdx + 1, slides.length);
                        } else {
                          Navigator.of(context).pop();
                        }
                      },
                      child: Text(clampedIdx < slides.length - 1 ? 'Next' : 'Done'),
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

class _SlideFrame extends StatelessWidget {
  const _SlideFrame({
    required this.bgTop,
    required this.bgBottom,
    required this.child,
  });

  final Color bgTop;
  final Color bgBottom;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [bgTop, bgBottom],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: const Color(0x1FEFEDE7),
          width: 1,
        ),
      ),
      child: child,
    );
  }
}

class _EmptyWrappedSlide extends StatelessWidget {
  const _EmptyWrappedSlide({required this.year});

  final int year;

  @override
  Widget build(BuildContext context) {
    return _SlideFrame(
      bgTop: const Color(0xFF1A3228),
      bgBottom: const Color(0xFF121C18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AwraqioLogo(
            size: 36,
            backgroundColor: AwraqioBrand.iconBg,
            borderRadius: 10,
          ),
          const SizedBox(height: 24),
          Text(
            'Year in pages · $year',
            style: FolioTheme.figureStyle(
              color: const Color(0xFF8EC5AD),
              size: 13,
              weight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Your reading story\nhas not begun yet',
            style: FolioTheme.editorialSerif.copyWith(
              color: const Color(0xFFEFEDE7),
              fontSize: 32,
              fontWeight: FontWeight.w500,
              height: 1.15,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Add books, log progress, or import your Readest data. Every slide here is calculated strictly from your own reading log.',
            style: TextStyle(
              color: Color(0xCCEFEDE7),
              fontSize: 15,
              height: 1.55,
            ),
          ),
        ],
      ),
    );
  }
}

class _CoverIntroSlide extends StatelessWidget {
  const _CoverIntroSlide({
    required this.year,
    required this.finishedCount,
    required this.goal,
    required this.totalLibrary,
  });

  final int year;
  final int finishedCount;
  final int goal;
  final int totalLibrary;

  @override
  Widget build(BuildContext context) {
    final pct = goal > 0 ? (finishedCount / goal).clamp(0.0, 1.0) : 0.0;
    return _SlideFrame(
      bgTop: const Color(0xFF1D382D),
      bgBottom: const Color(0xFF121F1A),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AwraqioLogo(
            size: 36,
            backgroundColor: AwraqioBrand.iconBg,
            borderRadius: 10,
          ),
          const Spacer(),
          Text(
            'AWRAQIO WRAPPED · $year',
            style: const TextStyle(
              color: Color(0xFF9ACBB5),
              fontSize: 12,
              fontWeight: FontWeight.w500,
              letterSpacing: 1.6,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            '$finishedCount ${finishedCount == 1 ? 'book' : 'books'}\nfinished',
            style: FolioTheme.editorialSerif.copyWith(
              color: const Color(0xFFEFEDE7),
              fontSize: 42,
              fontWeight: FontWeight.w500,
              height: 1.08,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 18),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 6,
              backgroundColor: const Color(0x28EFEDE7),
              color: const Color(0xFF9ACBB5),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${(pct * 100).round()}% of your $goal-book goal · $totalLibrary saved on your shelf',
            style: FolioTheme.figureStyle(
              color: const Color(0xCCEFEDE7),
              size: 13.5,
              weight: FontWeight.w400,
            ),
          ),
          const Spacer(),
          const Text(
            'Keep the pages. Quietly measured.',
            style: TextStyle(
              color: Color(0x88EFEDE7),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _VolumeSlide extends StatelessWidget {
  const _VolumeSlide({
    required this.year,
    required this.pagesEq,
    required this.hours,
    required this.audioHours,
    required this.activeDays,
    required this.streakDays,
  });

  final int year;
  final int pagesEq;
  final int hours;
  final int audioHours;
  final int activeDays;
  final int streakDays;

  @override
  Widget build(BuildContext context) {
    return _SlideFrame(
      bgTop: const Color(0xFF28231E),
      bgBottom: const Color(0xFF181513),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Time spent reading · $year',
            style: const TextStyle(
              color: Color(0xFFDAB468),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            pagesEq >= 1000 ? '${(pagesEq / 1000).toStringAsFixed(1)}k' : '$pagesEq',
            style: FolioTheme.editorialSerif.copyWith(
              color: const Color(0xFFEFEDE7),
              fontSize: 54,
              fontWeight: FontWeight.w500,
              height: 1.0,
              fontFeatures: FolioTheme.tabular,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'page-equivalents turned across all formats',
            style: TextStyle(color: Color(0xCCEFEDE7), fontSize: 15),
          ),
          const SizedBox(height: 36),
          Row(
            children: [
              Expanded(child: _WrappedStatTile(label: 'Hours logged', value: '${hours}h')),
              const SizedBox(width: 16),
              Expanded(child: _WrappedStatTile(label: 'Active days', value: '$activeDays')),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: _WrappedStatTile(label: 'Audiobook', value: '${audioHours}h')),
              const SizedBox(width: 16),
              Expanded(child: _WrappedStatTile(label: 'Current streak', value: '${streakDays}d')),
            ],
          ),
        ],
      ),
    );
  }
}

class _PeakMonthSlide extends StatelessWidget {
  const _PeakMonthSlide({
    required this.year,
    required this.monthName,
    required this.peakPages,
    required this.monthlyPages,
    required this.shortLabels,
    required this.peakIdx,
  });

  final int year;
  final String monthName;
  final int peakPages;
  final List<double> monthlyPages;
  final List<String> shortLabels;
  final int peakIdx;

  @override
  Widget build(BuildContext context) {
    final maxVal = monthlyPages.reduce(math.max);
    return _SlideFrame(
      bgTop: const Color(0xFF1F303B),
      bgBottom: const Color(0xFF141E24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'Your peak month',
            style: TextStyle(
              color: Color(0xFF8FB7CC),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            monthName,
            style: FolioTheme.editorialSerif.copyWith(
              color: const Color(0xFFEFEDE7),
              fontSize: 40,
              fontWeight: FontWeight.w500,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$peakPages pages eq. logged in $monthName $year',
            style: FolioTheme.figureStyle(
              color: const Color(0xCCEFEDE7),
              size: 14.5,
              weight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 36),
          SizedBox(
            height: 150,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(12, (i) {
                final ratio = maxVal <= 0
                    ? 0.04
                    : (monthlyPages[i] / maxVal).clamp(0.05, 1.0);
                final isPeak = i == peakIdx;
                return Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: FractionallySizedBox(
                            heightFactor: ratio,
                            widthFactor: 0.68,
                            child: Container(
                              decoration: BoxDecoration(
                                color: isPeak
                                    ? const Color(0xFF8FB7CC)
                                    : const Color(0x2EEFEDEE),
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(5),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        shortLabels[i],
                        style: TextStyle(
                          fontSize: 11,
                          color: isPeak
                              ? const Color(0xFFEFEDE7)
                              : const Color(0x77EFEDE7),
                          fontWeight: isPeak ? FontWeight.w600 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _StandoutBookSlide extends StatelessWidget {
  const _StandoutBookSlide({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context) {
    return _SlideFrame(
      bgTop: const Color(0xFF2B2420),
      bgBottom: const Color(0xFF171412),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'Longest finished read',
            style: TextStyle(
              color: Color(0xFFDAB468),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 24),
          Center(
            child: BookCover(
              book: book,
              width: 146,
              height: 218,
              borderRadius: 10,
            ),
          ),
          const SizedBox(height: 26),
          Text(
            book.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: FolioTheme.editorialSerif.copyWith(
              color: const Color(0xFFEFEDE7),
              fontSize: 24,
              fontWeight: FontWeight.w500,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${book.author} · ${book.lengthSummary}',
            style: FolioTheme.figureStyle(
              color: const Color(0xCCEFEDE7),
              size: 14,
              weight: FontWeight.w400,
            ),
          ),
          if (book.userRating != null) ...[
            const SizedBox(height: 10),
            StarRatingDisplay(
              rating: book.userRating!,
              size: 16,
            ),
          ],
        ],
      ),
    );
  }
}

class _ReadingDnaSlide extends StatelessWidget {
  const _ReadingDnaSlide({
    required this.topGenres,
    required this.topAuthor,
    required this.topAuthorCount,
    required this.formatCounts,
    required this.topCollection,
    required this.topCollectionCount,
  });

  final List<(String, int)> topGenres;
  final String? topAuthor;
  final int topAuthorCount;
  final Map<BookFormat, int> formatCounts;
  final String? topCollection;
  final int topCollectionCount;

  @override
  Widget build(BuildContext context) {
    final maxGenre = topGenres.isNotEmpty ? topGenres.first.$2 : 1;
    final sortedFormats = formatCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final favFormat = sortedFormats.isNotEmpty ? sortedFormats.first : null;

    return _SlideFrame(
      bgTop: const Color(0xFF2D232B),
      bgBottom: const Color(0xFF1A1419),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'Your reading signature',
            style: TextStyle(
              color: Color(0xFFCFA8C5),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            topGenres.isNotEmpty
                ? topGenres.first.$1
                : (favFormat != null ? favFormat.key.label : 'Eclectic reader'),
            style: FolioTheme.editorialSerif.copyWith(
              color: const Color(0xFFEFEDE7),
              fontSize: 34,
              fontWeight: FontWeight.w500,
              height: 1.12,
            ),
          ),
          const SizedBox(height: 24),
          if (topGenres.isNotEmpty) ...[
            for (final (name, count) in topGenres) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xE6EFEDE7), fontSize: 13.5),
                    ),
                  ),
                  Text(
                    '$count',
                    style: FolioTheme.figureStyle(
                      color: const Color(0xB3EFEDE7),
                      size: 12.5,
                      weight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: (count / maxGenre).clamp(0.1, 1.0),
                  minHeight: 5,
                  backgroundColor: const Color(0x20EFEDE7),
                  color: const Color(0xFFCFA8C5),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
          const SizedBox(height: 10),
          if (topAuthor != null)
            _WrappedMetaRow(
              label: 'Most read author',
              value: '$topAuthor ($topAuthorCount)',
            ),
          if (favFormat != null)
            _WrappedMetaRow(
              label: 'Favorite format',
              value: favFormat.key.label,
            ),
          if (topCollection != null && topCollectionCount > 0)
            _WrappedMetaRow(
              label: 'Top collection',
              value: '$topCollection ($topCollectionCount)',
            ),
        ],
      ),
    );
  }
}

class _QuoteSlide extends StatelessWidget {
  const _QuoteSlide({
    required this.totalQuotes,
    required this.quote,
    required this.bookTitle,
    required this.bookAuthor,
  });

  final int totalQuotes;
  final QuoteNote quote;
  final String bookTitle;
  final String bookAuthor;

  @override
  Widget build(BuildContext context) {
    return _SlideFrame(
      bgTop: const Color(0xFF21312A),
      bgBottom: const Color(0xFF141E1A),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$totalQuotes ${totalQuotes == 1 ? 'passage' : 'passages'} kept',
            style: FolioTheme.figureStyle(
              color: const Color(0xFF9ACBB5),
              size: 13,
              weight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const BookmarkTick(
                color: Color(0xFF9ACBB5),
                width: 3,
                height: 76,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  quote.text,
                  maxLines: 7,
                  overflow: TextOverflow.ellipsis,
                  style: FolioTheme.editorialSerif.copyWith(
                    color: const Color(0xFFEFEDE7),
                    fontSize: 21,
                    fontWeight: FontWeight.w400,
                    height: 1.48,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            bookTitle,
            style: const TextStyle(
              color: Color(0xE6EFEDE7),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (bookAuthor.isNotEmpty)
            Text(
              bookAuthor,
              style: const TextStyle(
                color: Color(0x99EFEDE7),
                fontSize: 13,
              ),
            ),
        ],
      ),
    );
  }
}

class _SummaryPosterSlide extends StatelessWidget {
  const _SummaryPosterSlide({
    required this.year,
    required this.finishedCount,
    required this.pagesEq,
    required this.hours,
    required this.streakDays,
    required this.peakMonth,
    required this.topGenre,
    required this.topAuthor,
    required this.featuredBooks,
    required this.onCopyText,
  });

  final int year;
  final int finishedCount;
  final int pagesEq;
  final int hours;
  final int streakDays;
  final String? peakMonth;
  final String? topGenre;
  final String? topAuthor;
  final List<Book> featuredBooks;
  final VoidCallback onCopyText;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: _SlideFrame(
        bgTop: const Color(0xFF1A3027),
        bgBottom: const Color(0xFF111715),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                AwraqioLogo(
                  size: 28,
                  backgroundColor: AwraqioBrand.iconBg,
                  borderRadius: 8,
                ),
                const SizedBox(width: 10),
                Text(
                  'Awraqio · $year',
                  style: FolioTheme.editorialSerif.copyWith(
                    color: const Color(0xFFEFEDE7),
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Copy summary',
                  icon: const Icon(
                    Icons.copy_rounded,
                    size: 18,
                    color: Color(0xCCEFEDE7),
                  ),
                  onPressed: onCopyText,
                ),
              ],
            ),
            const Spacer(),
            if (featuredBooks.isNotEmpty) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: featuredBooks
                    .map(
                      (b) => Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: BookCover(
                          book: b,
                          width: 58,
                          height: 88,
                          showFormatBadge: false,
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 22),
            ],
            Row(
              children: [
                Expanded(child: _WrappedStatTile(label: 'Books', value: '$finishedCount')),
                const SizedBox(width: 12),
                Expanded(
                  child: _WrappedStatTile(
                    label: 'Pages eq.',
                    value: pagesEq >= 1000
                        ? '${(pagesEq / 1000).toStringAsFixed(1)}k'
                        : '$pagesEq',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _WrappedStatTile(label: 'Hours', value: '${hours}h')),
                const SizedBox(width: 12),
                Expanded(child: _WrappedStatTile(label: 'Streak', value: '${streakDays}d')),
              ],
            ),
            const SizedBox(height: 18),
            if (peakMonth != null)
              _WrappedMetaRow(label: 'Peak month', value: peakMonth!),
            if (topGenre != null)
              _WrappedMetaRow(label: 'Top genre', value: topGenre!),
            if (topAuthor != null)
              _WrappedMetaRow(label: 'Most read', value: topAuthor!),
            const Spacer(),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFEFEDE7),
                  side: const BorderSide(color: Color(0x38EFEDE7)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(FolioRadius.pill),
                  ),
                ),
                icon: const Icon(Icons.copy_rounded, size: 16),
                label: const Text('Copy text summary'),
                onPressed: onCopyText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WrappedStatTile extends StatelessWidget {
  const _WrappedStatTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0x14EFEDE7),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: FolioTheme.editorialSerif.copyWith(
              color: const Color(0xFFEFEDE7),
              fontSize: 26,
              fontWeight: FontWeight.w500,
              fontFeatures: FolioTheme.tabular,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color: Color(0xA6EFEDE7),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _WrappedMetaRow extends StatelessWidget {
  const _WrappedMetaRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0x99EFEDE7),
              fontSize: 13,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFEFEDE7),
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
