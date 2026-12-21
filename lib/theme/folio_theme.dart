import 'package:material_ui/material_ui.dart';

/// Semantic color extension for Folio's warm editorial aesthetic.
@immutable
class FolioColors extends ThemeExtension<FolioColors> {
  const FolioColors({
    required this.paper,
    required this.surface,
    required this.surfaceMuted,
    required this.ink,
    required this.inkMuted,
    required this.divider,
    required this.forest,
    required this.terracotta,
    required this.gold,
    required this.plum,
    required this.slate,
  });

  final Color paper;
  final Color surface;
  final Color surfaceMuted;
  final Color ink;
  final Color inkMuted;
  final Color divider;
  final Color forest;
  final Color terracotta;
  final Color gold;
  final Color plum;
  final Color slate;

  static const FolioColors light = FolioColors(
    paper: Color(0xFFF7F2E8),
    surface: Color(0xFFFFFDF8),
    surfaceMuted: Color(0xFFEEE6D8),
    ink: Color(0xFF1F1B17),
    inkMuted: Color(0xFF6B5F54),
    divider: Color(0xFFE0D6C5),
    forest: Color(0xFF2B5243),
    terracotta: Color(0xFFC26242),
    gold: Color(0xFFC7933A),
    plum: Color(0xFF6E4C63),
    slate: Color(0xFF476478),
  );

  static const FolioColors dark = FolioColors(
    paper: Color(0xFF151311),
    surface: Color(0xFF201D1A),
    surfaceMuted: Color(0xFF2B2622),
    ink: Color(0xFFF2ECE0),
    inkMuted: Color(0xFFA99D8F),
    divider: Color(0xFF38322B),
    forest: Color(0xFF6BAE92),
    terracotta: Color(0xFFE08563),
    gold: Color(0xFFE5B55C),
    plum: Color(0xFFB58BA7),
    slate: Color(0xFF83A7BE),
  );

  @override
  FolioColors copyWith({
    Color? paper,
    Color? surface,
    Color? surfaceMuted,
    Color? ink,
    Color? inkMuted,
    Color? divider,
    Color? forest,
    Color? terracotta,
    Color? gold,
    Color? plum,
    Color? slate,
  }) {
    return FolioColors(
      paper: paper ?? this.paper,
      surface: surface ?? this.surface,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      divider: divider ?? this.divider,
      forest: forest ?? this.forest,
      terracotta: terracotta ?? this.terracotta,
      gold: gold ?? this.gold,
      plum: plum ?? this.plum,
      slate: slate ?? this.slate,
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
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      forest: Color.lerp(forest, other.forest, t)!,
      terracotta: Color.lerp(terracotta, other.terracotta, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
      plum: Color.lerp(plum, other.plum, t)!,
      slate: Color.lerp(slate, other.slate, t)!,
    );
  }
}

extension FolioThemeX on BuildContext {
  FolioColors get folio =>
      Theme.of(this).extension<FolioColors>() ?? FolioColors.light;
}

class FolioTheme {
  static const TextStyle editorialSerif = TextStyle(
    fontFamily: 'Georgia',
    fontFamilyFallback: ['Times New Roman', 'serif'],
  );

  static ThemeData light() => _build(FolioColors.light, Brightness.light);
  static ThemeData dark() => _build(FolioColors.dark, Brightness.dark);

  static ThemeData _build(FolioColors c, Brightness brightness) {
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: c.forest,
      onPrimary: brightness == Brightness.light
          ? const Color(0xFFFFFDF8)
          : const Color(0xFF102018),
      secondary: c.terracotta,
      onSecondary: const Color(0xFFFFFDF8),
      tertiary: c.gold,
      onTertiary: const Color(0xFF1F1B17),
      error: const Color(0xFFB33A3A),
      onError: Colors.white,
      surface: c.surface,
      onSurface: c.ink,
      surfaceContainerHighest: c.surfaceMuted,
      onSurfaceVariant: c.inkMuted,
      outline: c.divider,
      outlineVariant: c.divider,
    );

    final baseText = brightness == Brightness.light
        ? ThemeData.light().textTheme
        : ThemeData.dark().textTheme;

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: c.paper,
      dividerColor: c.divider,
      extensions: [c],
      textTheme: baseText.copyWith(
        displaySmall: editorialSerif.copyWith(
          color: c.ink,
          fontSize: 30,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
        headlineMedium: editorialSerif.copyWith(
          color: c.ink,
          fontSize: 24,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
        headlineSmall: editorialSerif.copyWith(
          color: c.ink,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
        titleLarge: editorialSerif.copyWith(
          color: c.ink,
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
        titleMedium: TextStyle(
          color: c.ink,
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
        bodyLarge: TextStyle(
          color: c.ink,
          fontSize: 15,
          height: 1.48,
        ),
        bodyMedium: TextStyle(
          color: c.inkMuted,
          fontSize: 13.5,
          height: 1.42,
        ),
        labelLarge: TextStyle(
          color: c.ink,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
        labelSmall: TextStyle(
          color: c.inkMuted,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.6,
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
          fontSize: 24,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: c.divider, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.surface,
        indicatorColor: c.forest.withValues(alpha: brightness == Brightness.light ? 0.13 : 0.22),
        elevation: 0,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? c.forest : c.inkMuted,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? c.forest : c.inkMuted,
            size: 23,
          );
        }),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: c.surface,
        indicatorColor: c.forest.withValues(alpha: brightness == Brightness.light ? 0.13 : 0.22),
        selectedIconTheme: IconThemeData(color: c.forest),
        unselectedIconTheme: IconThemeData(color: c.inkMuted),
        selectedLabelTextStyle: TextStyle(
          color: c.forest,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: c.inkMuted,
          fontWeight: FontWeight.w500,
          fontSize: 12,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: c.forest,
        foregroundColor: colorScheme.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        hintStyle: TextStyle(color: c.inkMuted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: c.forest, width: 1.4),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: c.surface,
        selectedColor: c.forest.withValues(alpha: brightness == Brightness.light ? 0.14 : 0.25),
        side: BorderSide(color: c.divider),
        labelStyle: TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: c.ink,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        modalBackgroundColor: c.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: c.ink,
        contentTextStyle: TextStyle(color: c.paper, fontSize: 13.5),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}
