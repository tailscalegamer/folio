import 'package:material_ui/material_ui.dart';

import '../data/seed_data.dart';
import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pageController = PageController();
  int _page = 0;

  late TextEditingController _nameCtrl;
  late TextEditingController _handleCtrl;
  late TextEditingController _bioCtrl;
  int _avatarHex = 0xFF2B5243;
  double _annualGoal = 12;
  final Set<BookFormat> _formats = {BookFormat.physical, BookFormat.ebook};
  final Set<String> _genres = {};
  final Set<String> _moods = {};
  final Set<String> _excludedWarnings = {};

  static const _avatarPalette = [
    0xFF2B5243,
    0xFFC26242,
    0xFF476478,
    0xFF6E4C63,
    0xFFB38632,
    0xFF3A4F41,
  ];

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController();
    _handleCtrl = TextEditingController();
    _bioCtrl = TextEditingController();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final store = FolioScope.of(context);
    if (_nameCtrl.text.isEmpty && store.profile.displayName != 'Reader') {
      _nameCtrl.text = store.profile.displayName;
      _handleCtrl.text = store.profile.handle;
      _bioCtrl.text = store.profile.bio;
      _avatarHex = store.profile.avatarHex;
      _annualGoal = store.annualGoal.toDouble();
      _formats
        ..clear()
        ..addAll(store.profile.preferredFormats);
      _genres
        ..clear()
        ..addAll(store.profile.favoriteGenres);
      _moods
        ..clear()
        ..addAll(store.profile.favoriteMoods);
      _excludedWarnings
        ..clear()
        ..addAll(store.excludedWarnings);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _nameCtrl.dispose();
    _handleCtrl.dispose();
    _bioCtrl.dispose();
    super.dispose();
  }

  void _next() {
    if (_page < 3) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finish();
    }
  }

  void _finish() {
    FolioScope.of(context).completeOnboarding(
      displayName: _nameCtrl.text,
      handle: _handleCtrl.text,
      bio: _bioCtrl.text,
      avatarHex: _avatarHex,
      annualGoal: _annualGoal.round(),
      preferredFormats: _formats.toList(),
      favoriteGenres: _genres.toList(),
      favoriteMoods: _moods.toList(),
      excludedWarnings: _excludedWarnings,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.folio;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Top bar with progress dots + Skip
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 4),
              child: Row(
                children: [
                  Row(
                    children: List.generate(4, (i) {
                      final active = i == _page;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.only(right: 6),
                        height: 6,
                        width: active ? 22 : 6,
                        decoration: BoxDecoration(
                          color: active ? c.forest : c.divider,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      );
                    }),
                  ),
                  const Spacer(),
                  if (_page < 3)
                    TextButton(
                      onPressed: _finish,
                      child: const Text('Skip'),
                    ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (i) => setState(() => _page = i),
                children: [
                  _buildLandingPage(c),
                  _buildFamiliarizationPage(c),
                  _buildProfileStep(c),
                  _buildPreferencesStep(c),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Row(
                children: [
                  if (_page > 0)
                    TextButton(
                      onPressed: () => _pageController.previousPage(
                        duration: const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                      ),
                      child: const Text('Back'),
                    )
                  else
                    const SizedBox(width: 64),
                  const Spacer(),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: c.forest,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 28,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: _next,
                    child: Text(
                      _page == 0
                          ? 'Get Started'
                          : (_page == 3 ? 'Start Reading' : 'Continue'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLandingPage(FolioColors c) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: c.forest,
              borderRadius: BorderRadius.circular(22),
              boxShadow: [
                BoxShadow(
                  color: c.forest.withValues(alpha: 0.25),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: const Icon(
              Icons.auto_stories_rounded,
              size: 36,
              color: Color(0xFFFFF8EC),
            ),
          ),
          const SizedBox(height: 28),
          Text(
            'FOLIO',
            style: TextStyle(
              color: c.terracotta,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.4,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Every book,\nevery format,\nquietly yours.',
            style: FolioTheme.editorialSerif.copyWith(
              color: c.ink,
              fontSize: 38,
              height: 1.08,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Track print, e-books, audiobooks, and manga. Capture quotes, discover real titles via Open Library, and build honest reading stats saved directly on your device.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: c.inkMuted,
                ),
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.surfaceMuted,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                Icon(Icons.verified_user_outlined, size: 18, color: c.forest),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Starts completely fresh — zero fake books or stats preloaded.',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: c.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFamiliarizationPage(FolioColors c) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      children: [
        Text(
          'How Folio works',
          style: Theme.of(context).textTheme.displaySmall,
        ),
        const SizedBox(height: 6),
        Text(
          'Everything you need to build a reading habit, all in one place.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 24),
        _TourCard(
          icon: Icons.qr_code_scanner_rounded,
          accent: c.forest,
          title: 'Scan, Search, or Add Manually',
          body:
              'Scan real ISBN barcodes with your camera or search Open Library for metadata and cover thumbnails. Offline or obscure edition? Add it manually anytime with a clean fallback cover.',
        ),
        const SizedBox(height: 12),
        _TourCard(
          icon: Icons.headphones_rounded,
          accent: c.terracotta,
          title: 'All Four Formats Supported',
          body:
              'Track pages for physical books, % for EPUB/PDFs, hours/mins with playback speed for audiobooks, and chapters for comics & manga.',
        ),
        const SizedBox(height: 12),
        _TourCard(
          icon: Icons.insights_rounded,
          accent: c.gold,
          title: 'Real Stats, Quotes & Wrapped',
          body:
              'Every reading session you log lights up your streak heatmap, monthly chart, format donut, and Year-in-Review deck—zero dummy numbers.',
        ),
        const SizedBox(height: 12),
        _TourCard(
          icon: Icons.groups_outlined,
          accent: c.slate,
          title: 'Local-First Until You Connect a Server',
          body:
              'Your library, notes, profile, and reviews stay saved on this device. Real friend feeds and buddy reads unlock once a backend server is connected.',
        ),
      ],
    );
  }

  Widget _buildProfileStep(FolioColors c) {
    final initials = _nameCtrl.text.trim().isEmpty
        ? 'R'
        : _nameCtrl.text
            .trim()
            .split(RegExp(r'\s+'))
            .take(2)
            .map((p) => p[0].toUpperCase())
            .join();

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      children: [
        Text(
          'Create your profile',
          style: Theme.of(context).textTheme.displaySmall,
        ),
        const SizedBox(height: 6),
        Text(
          'Stored locally on your device — editable anytime in Profile.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 24),
        Center(
          child: CircleAvatar(
            radius: 40,
            backgroundColor: Color(_avatarHex),
            child: Text(
              initials,
              style: FolioTheme.editorialSerif.copyWith(
                color: Colors.white,
                fontSize: 28,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: _avatarPalette.map((hex) {
            final selected = _avatarHex == hex;
            return GestureDetector(
              onTap: () => setState(() => _avatarHex = hex),
              child: Container(
                width: 30,
                height: 30,
                margin: const EdgeInsets.symmetric(horizontal: 5),
                decoration: BoxDecoration(
                  color: Color(hex),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? c.ink : Colors.transparent,
                    width: 2.5,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _nameCtrl,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Display name',
            hintText: 'e.g., Samira Rahman',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _handleCtrl,
          decoration: const InputDecoration(
            labelText: 'Reader handle (optional)',
            hintText: '@samirareads',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _bioCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Short bio (optional)',
            hintText: 'Sci-fi nights, manga weekends, tea always.',
          ),
        ),
      ],
    );
  }

  Widget _buildPreferencesStep(FolioColors c) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
      children: [
        Text(
          'Personalize Folio',
          style: Theme.of(context).textTheme.displaySmall,
        ),
        const SizedBox(height: 6),
        Text(
          'Set your goal, formats, and content filters.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${DateTime.now().year} Reading Goal',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      '${_annualGoal.round()} books',
                      style: TextStyle(
                        color: c.forest,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _annualGoal,
                  min: 1,
                  max: 100,
                  divisions: 99,
                  activeColor: c.forest,
                  onChanged: (v) => setState(() => _annualGoal = v),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        Text('Preferred Formats', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: BookFormat.values.map((f) {
            final sel = _formats.contains(f);
            return FilterChip(
              avatar: Icon(f.icon, size: 15),
              label: Text(f.label),
              selected: sel,
              onSelected: (_) => setState(() {
                sel ? _formats.remove(f) : _formats.add(f);
              }),
            );
          }).toList(),
        ),
        const SizedBox(height: 18),
        Text('Favorite Genres', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: SeedData.allGenres.take(8).map((g) {
            final sel = _genres.contains(g);
            return FilterChip(
              label: Text(g),
              selected: sel,
              onSelected: (_) => setState(() {
                sel ? _genres.remove(g) : _genres.add(g);
              }),
            );
          }).toList(),
        ),
        const SizedBox(height: 18),
        Text('Favorite Moods', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: SeedData.allMoods.take(7).map((m) {
            final sel = _moods.contains(m);
            return FilterChip(
              label: Text(m),
              selected: sel,
              onSelected: (_) => setState(() {
                sel ? _moods.remove(m) : _moods.add(m);
              }),
            );
          }).toList(),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Icon(Icons.shield_outlined, size: 16, color: c.terracotta),
            const SizedBox(width: 6),
            Text(
              'Hide Content Warnings in Discover',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: SeedData.allContentWarnings.map((w) {
            final sel = _excludedWarnings.contains(w);
            return FilterChip(
              label: Text(w),
              selected: sel,
              selectedColor: c.terracotta.withValues(alpha: 0.18),
              onSelected: (_) => setState(() {
                sel ? _excludedWarnings.remove(w) : _excludedWarnings.add(w);
              }),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _TourCard extends StatelessWidget {
  const _TourCard({
    required this.icon,
    required this.accent,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: accent, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(body, style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
