import 'package:material_ui/material_ui.dart';

import '../data/seed_data.dart';
import '../models/book.dart';
import '../state/folio_store.dart';
import '../theme/folio_theme.dart';
import '../widgets/awraqio_logo.dart';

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
  int _avatarHex = 0xFF234D3C;
  double _annualGoal = 12;
  final Set<BookFormat> _formats = {BookFormat.physical, BookFormat.ebook};
  final Set<String> _genres = {};
  final Set<String> _moods = {};
  final Set<String> _excludedWarnings = {};

  static const _avatarPalette = [
    0xFF234D3C,
    0xFF3E586B,
    0xFF61455A,
    0xFF8C4630,
    0xFF6E6254,
    0xFF2C3230,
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
        duration: FolioMotion.duration(context, FolioMotion.slow),
        curve: FolioMotion.curve,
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
        child: FolioPageFrame(
          child: Column(
            children: [
              // Quiet progress header + Skip
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 12, 4),
                child: Row(
                  children: [
                    Row(
                      children: List.generate(4, (i) {
                        final active = i == _page;
                        return AnimatedContainer(
                          duration: FolioMotion.duration(context, FolioMotion.normal),
                          curve: FolioMotion.curve,
                          margin: const EdgeInsets.only(right: 4),
                          height: 4,
                          width: active ? 24 : 8,
                          decoration: BoxDecoration(
                            color: active ? c.forest : c.surfaceMuted,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        );
                      }),
                    ),
                    const Spacer(),
                    if (_page < 3)
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: c.inkSecondary),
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
              Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: c.divider, width: 1)),
                ),
                child: Row(
                  children: [
                    if (_page > 0)
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: c.inkSecondary),
                        onPressed: () => _pageController.previousPage(
                          duration: FolioMotion.duration(context, FolioMotion.normal),
                          curve: FolioMotion.curve,
                        ),
                        child: const Text('Back'),
                      )
                    else
                      const SizedBox(width: 64),
                    const Spacer(),
                    FilledButton(
                      onPressed: _next,
                      child: Text(
                        _page == 0
                            ? 'Get started'
                            : (_page == 3 ? 'Start reading' : 'Continue'),
                      ),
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

  Widget _buildLandingPage(FolioColors c) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const AwraqioLogo(
                size: 36,
                backgroundColor: AwraqioBrand.iconBg,
                borderRadius: FolioRadius.control,
              ),
              const SizedBox(width: FolioSpace.s3),
              Text(
                'Awraqio',
                style: FolioTheme.editorialSerif.copyWith(
                  color: c.ink,
                  fontSize: 24,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.3,
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),
          Text(
            'Every book,\nevery format,\nkept in one place',
            style: FolioTheme.editorialSerif.copyWith(
              color: c.ink,
              fontSize: 34,
              height: 1.12,
              fontWeight: FontWeight.w500,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Track print, e-books, audiobooks, and manga. Search Open Library, AniList, and Google Books, save quotes, and keep your reading log on this device.',
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: c.inkSecondary,
                ),
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(FolioRadius.card),
              border: Border.all(color: c.divider),
            ),
            child: Row(
              children: [
                Icon(Icons.verified_user_outlined, size: 18, color: c.forest),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Starts completely empty with local JSON backup',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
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
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
      children: [
        Text(
          'How Awraqio works',
          style: Theme.of(context).textTheme.displaySmall,
        ),
        const SizedBox(height: 8),
        Text(
          'Four tools built around a quiet personal reading log',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 24),
        const _TourCard(
          icon: Icons.qr_code_scanner_rounded,
          title: 'Scan, search, or add manually',
          body:
              'Scan ISBN barcodes with your camera or search Open Library, AniList, and Google Books. Add obscure editions manually with a custom gallery or camera cover.',
        ),
        const SizedBox(height: 12),
        const _TourCard(
          icon: Icons.headphones_rounded,
          title: 'All four reading formats',
          body:
              'Log pages for print, percentages for EPUB and PDF, listening minutes with playback speed for audiobooks, and chapters for comics and manga.',
        ),
        const SizedBox(height: 12),
        const _TourCard(
          icon: Icons.insights_rounded,
          title: 'Real stats, quotes, and Wrapped',
          body:
              'Every reading session updates your streak heatmap, monthly chart, format ledger, and year-in-review story cards.',
        ),
        const SizedBox(height: 12),
        const _TourCard(
          icon: Icons.cloud_off_outlined,
          title: 'Local-first until you add a server',
          body:
              'Your library, notes, profile, and backups stay on this device. Shared feeds and buddy reads stay turned off until a server is connected.',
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
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
      children: [
        Text(
          'Your profile',
          style: Theme.of(context).textTheme.displaySmall,
        ),
        const SizedBox(height: 8),
        Text(
          'Saved locally on this device and editable anytime',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 24),
        Center(
          child: Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: Color(_avatarHex),
              shape: BoxShape.circle,
              border: Border.all(color: c.divider, width: 1),
            ),
            alignment: Alignment.center,
            child: Text(
              initials,
              style: FolioTheme.editorialSerif.copyWith(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: _avatarPalette.map((hex) {
            final selected = _avatarHex == hex;
            return Semantics(
              button: true,
              label: 'Choose avatar color',
              child: GestureDetector(
                onTap: () => setState(() => _avatarHex = hex),
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Center(
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Color(hex),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: selected ? c.ink : Colors.transparent,
                          width: 2,
                        ),
                      ),
                    ),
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
            hintText: 'Samira Rahman',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _handleCtrl,
          decoration: const InputDecoration(
            labelText: 'Handle (optional)',
            hintText: '@samirareads',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _bioCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Short bio (optional)',
            hintText: 'Sci-fi nights, manga weekends',
          ),
        ),
      ],
    );
  }

  Widget _buildPreferencesStep(FolioColors c) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
      children: [
        Text(
          'Reading preferences',
          style: Theme.of(context).textTheme.displaySmall,
        ),
        const SizedBox(height: 8),
        Text(
          'Set your annual goal, formats, and content filters',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 24),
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
                      '${DateTime.now().year} reading goal',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      '${_annualGoal.round()} books',
                      style: FolioTheme.figureStyle(
                        color: c.forest,
                        size: 15,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Slider(
                  value: _annualGoal,
                  min: 1,
                  max: 100,
                  divisions: 99,
                  onChanged: (v) => setState(() => _annualGoal = v),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Text('Preferred formats', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: BookFormat.values.map((f) {
            final sel = _formats.contains(f);
            return FilterChip(
              avatar: Icon(f.icon, size: 16, color: sel ? c.forest : c.inkMuted),
              label: Text(f.label),
              selected: sel,
              onSelected: (_) => setState(() {
                sel ? _formats.remove(f) : _formats.add(f);
              }),
            );
          }).toList(),
        ),
        const SizedBox(height: 20),
        Text('Favorite genres', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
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
        const SizedBox(height: 20),
        Text('Favorite moods', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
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
        const SizedBox(height: 20),
        Text(
          'Hide content warnings in Discover',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: SeedData.allContentWarnings.map((w) {
            final sel = _excludedWarnings.contains(w);
            return FilterChip(
              label: Text(w),
              selected: sel,
              selectedColor: c.terracotta.withValues(alpha: 0.14),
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
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = context.folio;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: c.surfaceMuted,
                borderRadius: BorderRadius.circular(FolioRadius.control),
              ),
              child: Icon(icon, color: c.inkSecondary, size: 18),
            ),
            const SizedBox(width: 12),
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
