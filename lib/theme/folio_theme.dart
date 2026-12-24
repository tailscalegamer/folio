import 'package:material_ui/material_ui.dart';

/// Shared spacing scale on a strict 4px grid.
class FolioSpace {
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 20;
  static const double s6 = 24;
  static const double s7 = 28;
  static const double s8 = 32;
  static const double s10 = 40;
  static const double s12 = 48;

  static const double pageX = 20;
  static const double cardPad = 18;
  static const double sectionGap = 28;
  static const double listGap = 12;
  static const double maxContentWidth = 840;
}

/// Nested corner radii scale: softer, calmer silhouettes without losing structure.
class FolioRadius {
  static const double xs = 6;
  static const double sm = 8;
  static const double control = 12;
  static const double card = 16;
  static const double sheet = 24;
  static const double pill = 999;
}

/// Single easing curve and gentle, deliberate durations.
class FolioMotion {
  static const Curve curve = Curves.easeOutCubic;
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration normal = Duration(milliseconds: 240);
  static const Duration slow = Duration(milliseconds: 340);

  static Duration duration(BuildContext context, Duration base) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : base;
}

/// Semantic color tokens built from one warm paper/ink neutral ramp
/// and a single library-forest accent so book covers carry the color.
@immutable
class FolioColors extends ThemeExtension<FolioColors> {
  const FolioColors({
    required this.paper,
    required this.surface,
    required this.surfaceMuted,
    required this.ink,
    required this.inkSecondary,
    required this.inkMuted,
    required this.divider,
    required this.forest,
    required this.terracotta,
    required this.gold,
    required this.plum,
    required this.slate,
    required this.danger,
  });

  final Color paper;
  final Color surface;
  final Color surfaceMuted;
  final Color ink;
  final Color inkSecondary;
  final Color inkMuted;
  final Color divider;
  /// Primary chrome accent (forest ink).
  final Color forest;
  /// Semantic warning / spoiler / highlight series only.
  final Color terracotta;
  /// Semantic star / secondary chart series only.
  final Color gold;
  /// Secondary chart series only.
  final Color plum;
  /// Secondary chart series only.
  final Color slate;
  /// Semantic destructive / error state.
  final Color danger;

  /// Soft sage wash for featured goal cards, selected rows, and calm callouts.
  Color get forestWash => forest.withValues(alpha: 0.08);
  Color get forestBorder => forest.withValues(alpha: 0.22);

  // Warm cotton paper light ramp (soft ivory surfaces instead of stark #FFFFFF).
  static const FolioColors light = FolioColors(
    paper: Color(0xFFF5F3EC),
    surface: Color(0xFFFCFBF7),
    surfaceMuted: Color(0xFFEAE6DC),
    ink: Color(0xFF1C1A17),
    inkSecondary: Color(0xFF4F4B44),
    inkMuted: Color(0xFF6B655B),
    divider: Color(0x101C1A17), // ~6.3% warm ink hairline
    forest: Color(0xFF234D3C),
    terracotta: Color(0xFF9F472B),
    gold: Color(0xFF946B1E),
    plum: Color(0xFF61455A),
    slate: Color(0xFF3E586B),
    danger: Color(0xFFA12C2C),
  );

  // Warm charcoal ink dark ramp (all text >= 4.5:1 on paper & surface).
  static const FolioColors dark = FolioColors(
    paper: Color(0xFF121210),
    surface: Color(0xFF191816),
    surfaceMuted: Color(0xFF23211E),
    ink: Color(0xFFEFEDE7),
    inkSecondary: Color(0xFFB7B2A8),
    inkMuted: Color(0xFF948F86),
    divider: Color(0x14EFEDE7), // ~8% warm hairline
    forest: Color(0xFF79B39B),
    terracotta: Color(0xFFE08C6E),
    gold: Color(0xFFDAB468),
    plum: Color(0xFFB791AC),
    slate: Color(0xFF8AA8BD),
    danger: Color(0xFFE37878),
  );

  @override
  FolioColors copyWith({
    Color? paper,
    Color? surface,
    Color? surfaceMuted,
    Color? ink,
    Color? inkSecondary,
    Color? inkMuted,
    Color? divider,
    Color? forest,
    Color? terracotta,
    Color? gold,
    Color? plum,
    Color? slate,
    Color? danger,
  }) {
    return FolioColors(
      paper: paper ?? this.paper,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      ink: ink ?? this.ink,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkMuted: inkMuted ?? this.inkMuted,
      divider: divider ?? this.divider,
      forest: forest ?? this.forest,
      terracotta: terracotta ?? this.terracotta,
      gold: gold ?? this.gold,
      plum: plum ?? this.plum,
      slate: slate ?? this.slate,
      danger: danger ?? this.danger,
    );
  }

  @override
  FolioColors lerp(ThemeExtension<FolioColors>? other, double t) {
    if (other is! FolioColors) return this;
    return FolioColors(
      paper: Color.lerp(paper, other.paper, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceMuted: Color.lerp(surfaceMuted, other.surfaceMuted, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      forest: Color.lerp(forest, other.forest, t)!,
      terracotta: Color.lerp(terracotta, other.terracotta, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      plum: Color.lerp(plum, other.plum, t)!,
      slate: Color.lerp(slate, other.slate, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
    );
  }
}

extension FolioThemeX on BuildContext {
  FolioColors get folio =>
      Theme.of(this).extension<FolioColors>() ?? FolioColors.light;
}

class FolioTheme {
  /// Bundled warm editorial serif (Lora) used for page titles, book titles, and quotes.
  /// Includes fallbacks so Bangla and CJK scripts render cleanly on all platforms.
  static const TextStyle editorialSerif = TextStyle(
    fontFamily: 'Lora',
    fontFamilyFallback: [
      'Georgia',
      'Noto Serif',
      'Noto Sans Bengali',
      'Noto Sans CJK JP',
      'Times New Roman',
      'serif',
    ],
  );

  /// Subtle warm diffuse shadows for elevated cards and book surfaces in light mode.
  static List<BoxShadow> softCardShadow(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (isDark) return const [];
    return [
      BoxShadow(
        color: const Color(0xFF1C1A17).withValues(alpha: 0.035),
        blurRadius: 14,
        offset: const Offset(0, 4),
      ),
      BoxShadow(
        color: const Color(0xFF1C1A17).withValues(alpha: 0.025),
        blurRadius: 3,
        offset: const Offset(0, 1),
      ),
    ];
  }

  /// Monospace helper with tabular figures for counts, dates, pages, and axes.
  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static TextStyle figureStyle({
    required Color color,
    double size = 13,
    FontWeight weight = FontWeight.w500,
    double height = 1.25,
  }) =>
      TextStyle(
        color: color,
        fontSize: size,
        fontWeight: weight,
        height: height,
        fontFeatures: tabular,
      );

  static ThemeData light() => _build(FolioColors.light, Brightness.light);
  static ThemeData dark() => _build(FolioColors.dark, Brightness.dark);

  static ThemeData _build(FolioColors c, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: c.forest,
      onPrimary: isDark ? const Color(0xFF0E1B15) : const Color(0xFFFCFBF7),
      secondary: c.ink,
      onSecondary: c.surface,
      tertiary: c.gold,
      onTertiary: c.ink,
      error: c.danger,
      onError: isDark ? const Color(0xFF1A0D0D) : const Color(0xFFFFFFFF),
      surface: c.surface,
      onSurface: c.ink,
      surfaceContainerHighest: c.surfaceMuted,
      onSurfaceVariant: c.inkMuted,
      outline: c.divider,
      outlineVariant: c.divider,
    );

    final baseText =
        isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: c.paper,
      dividerColor: c.divider,
      splashFactory: NoSplash.splashFactory,
      highlightColor: c.ink.withValues(alpha: 0.04),
      hoverColor: c.ink.withValues(alpha: 0.03),
      extensions: [c],
      textTheme: baseText.copyWith(
        displaySmall: editorialSerif.copyWith(
          color: c.ink,
          fontSize: 28,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.4,
          height: 1.15,
        ),
        headlineMedium: editorialSerif.copyWith(
          color: c.ink,
          fontSize: 22,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.25,
          height: 1.2,
        ),
        headlineSmall: editorialSerif.copyWith(
          color: c.ink,
          fontSize: 18,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.15,
          height: 1.28,
        ),
        titleLarge: editorialSerif.copyWith(
          color: c.ink,
          fontSize: 16,
          fontWeight: FontWeight.w500,
          height: 1.32,
        ),
        titleMedium: TextStyle(
          color: c.ink,
          fontSize: 15,
          fontWeight: FontWeight.w500,
          height: 1.35,
        ),
        bodyLarge: TextStyle(
          color: c.ink,
          fontSize: 15,
          fontWeight: FontWeight.w400,
          height: 1.55,
        ),
        bodyMedium: TextStyle(
          color: c.inkSecondary,
          fontSize: 13.5,
          fontWeight: FontWeight.w400,
          height: 1.48,
        ),
        labelLarge: TextStyle(
          color: c.ink,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
          height: 1.25,
        ),
        labelSmall: TextStyle(
          color: c.inkMuted,
          fontSize: 12,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.05,
          height: 1.25,
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: c.paper,
        foregroundColor: c.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: editorialSerif.copyWith(
          color: c.ink,
          fontSize: 20,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.2,
        ),
        iconTheme: IconThemeData(color: c.inkSecondary, size: 20),
      ),
      iconTheme: IconThemeData(color: c.inkSecondary, size: 20),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: isDark ? 0 : 0.6,
        shadowColor: const Color(0x181C1A17),
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FolioRadius.card),
          side: BorderSide(
            color: c.ink.withValues(alpha: isDark ? 0.07 : 0.045),
            width: 0.8,
          ),
        ),
        margin: EdgeInsets.zero,
      ),
      dividerTheme: DividerThemeData(
        color: c.divider,
        thickness: 1,
        space: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 66,
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: c.forestWash,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FolioRadius.pill),
        ),
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
            color: selected ? c.forest : c.inkMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? c.forest : c.inkMuted,
            size: 21,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: c.surface,
        indicatorColor: c.forestWash,
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FolioRadius.pill),
        ),
        selectedIconTheme: IconThemeData(color: c.forest, size: 21),
        unselectedIconTheme: IconThemeData(color: c.inkMuted, size: 20),
        selectedLabelTextStyle: TextStyle(
          color: c.forest,
          fontWeight: FontWeight.w500,
          fontSize: 12,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: c.inkMuted,
          fontWeight: FontWeight.w400,
          fontSize: 12,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: isDark ? c.ink : c.forest,
        foregroundColor: isDark ? c.paper : const Color(0xFFFCFBF7),
        elevation: 2,
        highlightElevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FolioRadius.pill),
        ),
        extendedTextStyle: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: isDark ? c.ink : c.forest,
          foregroundColor: isDark ? c.paper : const Color(0xFFFCFBF7),
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          elevation: 0,
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(FolioRadius.control),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: c.ink,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          side: BorderSide(color: c.ink.withValues(alpha: 0.12), width: 1),
          textStyle: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(FolioRadius.control),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: c.forest,
          minimumSize: const Size(44, 40),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          textStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(FolioRadius.control),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(44, 44),
          foregroundColor: c.inkSecondary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(FolioRadius.control),
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(FolioRadius.control),
            ),
          ),
          side: WidgetStatePropertyAll(
            BorderSide(color: c.ink.withValues(alpha: 0.10)),
          ),
          backgroundColor: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.selected) ? c.forestWash : c.surface),
          foregroundColor: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.selected) ? c.forest : c.inkSecondary),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        hintStyle: TextStyle(color: c.inkMuted, fontWeight: FontWeight.w400),
        labelStyle: TextStyle(color: c.inkSecondary, fontWeight: FontWeight.w400),
        helperStyle: TextStyle(color: c.inkMuted, fontSize: 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(FolioRadius.control),
          borderSide: BorderSide(color: c.ink.withValues(alpha: 0.10)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(FolioRadius.control),
          borderSide: BorderSide(color: c.ink.withValues(alpha: 0.10)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(FolioRadius.control),
          borderSide: BorderSide(color: c.forest, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(FolioRadius.control),
          borderSide: BorderSide(color: c.danger, width: 1.2),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surface,
        selectedColor: c.forestWash,
        checkmarkColor: c.forest,
        side: WidgetStateBorderSide.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return BorderSide(
            color: selected
                ? c.forestBorder
                : c.ink.withValues(alpha: isDark ? 0.10 : 0.07),
          );
        }),
        labelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: c.inkSecondary,
        ),
        secondaryLabelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
          color: c.forest,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FolioRadius.control),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        modalBackgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: c.inkMuted.withValues(alpha: 0.30),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(FolioRadius.sheet)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FolioRadius.card),
          side: BorderSide(color: c.ink.withValues(alpha: 0.08)),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: c.forest,
        inactiveTrackColor: c.surfaceMuted,
        thumbColor: c.forest,
        overlayColor: c.forest.withValues(alpha: 0.12),
        trackHeight: 4,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? c.surface : c.inkMuted),
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? c.forest : c.surfaceMuted),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? Colors.transparent : c.divider),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.ink,
        contentTextStyle: TextStyle(color: c.paper, fontSize: 13.5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FolioRadius.control),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: c.forest,
        linearTrackColor: c.surfaceMuted,
        linearMinHeight: 4,
      ),
    );
  }
}

/// Reusable signature detail: a crisp vertical cloth-ribbon tick marking
/// active reading cards, quote origins, and primary featured blocks.
class BookmarkTick extends StatelessWidget {
  const BookmarkTick({
    super.key,
    this.color,
    this.width = 3,
    this.height = 24,
  });

  final Color? color;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color ?? context.folio.forest,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

/// Responsive centered container keeping wide tablet/desktop layouts legible.
class FolioPageFrame extends StatelessWidget {
  const FolioPageFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: FolioSpace.maxContentWidth),
        child: child,
      ),
    );
  }
}
