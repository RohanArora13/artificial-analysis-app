import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The themes to choose from: three light ones and three dark ones.
enum AppTheme {
  official('Official', Brightness.light),
  latte('Catppuccin Latte', Brightness.light),
  solarized('Solarized Light', Brightness.light),
  dracula('Dracula', Brightness.dark),
  nord('Nord', Brightness.dark),
  gruvbox('Gruvbox Dark', Brightness.dark);

  const AppTheme(this.label, this.brightness);

  final String label;
  final Brightness brightness;

  static List<AppTheme> of(Brightness brightness) =>
      values.where((t) => t.brightness == brightness).toList();

  AppColors get colors => switch (this) {
    official => AppColors.official,
    latte => AppColors.latte,
    solarized => AppColors.solarized,
    dracula => AppColors.dracula,
    nord => AppColors.nord,
    gruvbox => AppColors.gruvbox,
  };
}

/// Every color the app draws with. Read it with `context.colors`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.brightness,
    required this.paper,
    required this.surface,
    required this.control,
    required this.border,
    required this.grid,
    required this.ink,
    required this.muted,
    required this.selected,
    required this.onSelected,
    required this.accent,
    required this.accentSoft,
    required this.pink,
    required this.orange,
    required this.yellow,
    required this.banner,
    required this.onBanner,
  });

  final Brightness brightness;

  /// The page, and from quiet to strong: fields and tracks, buttons, and lines.
  final Color paper, surface, control, border;

  /// Dashed lines in charts.
  final Color grid;

  /// Text, and less important text.
  final Color ink, muted;

  /// The chosen tab or the main button, and what is written on it.
  final Color selected, onSelected;

  /// Section markers.
  final Color accent, accentSoft, pink, orange, yellow;

  /// The home page banner's gradient, from the bottom left, and its text.
  final List<Color> banner;
  final Color onBanner;

  static Color _hsl(double h, double s, double l) =>
      HSLColor.fromAHSL(1, h, s / 100, l / 100).toColor();

  /// Colors from the CSS variables on artificialanalysis.ai.
  static final official = AppColors(
    brightness: Brightness.light,
    paper: const Color(0xFFFFFFFF),
    surface: const Color(0xFFF5F5F5),
    control: const Color(0xFFE7E7E7),
    border: const Color(0xFFD9D9D9),
    grid: const Color(0xFFBFBFBF),
    ink: const Color(0xFF000000),
    muted: const Color(0xFF6B6B6B),
    selected: const Color(0xFF000000),
    onSelected: const Color(0xFFFFFFFF),
    accent: _hsl(262.46, 97.91, 62.55),
    accentSoft: _hsl(266.36, 100, 79.02),
    pink: _hsl(289.78, 97.12, 72.75),
    orange: _hsl(19.8, 100, 60.2),
    yellow: _hsl(53.07, 98.43, 50),
    banner: [
      _hsl(307.16, 100, 13.14),
      _hsl(261.54, 98.2, 54.9),
      _hsl(262.46, 97.91, 62.55),
      _hsl(289.78, 97.12, 72.75),
    ],
    onBanner: const Color(0xFFFFFFFF),
  );

  // The palettes below follow the published ones. Grey text is a little stronger where the
  // original is too faint to read at this app's small sizes.

  static const latte = AppColors(
    brightness: Brightness.light,
    paper: Color(0xFFEFF1F5),
    surface: Color(0xFFE6E9EF),
    control: Color(0xFFDCE0E8),
    border: Color(0xFFCCD0DA),
    grid: Color(0xFFBCC0CC),
    ink: Color(0xFF4C4F69),
    muted: Color(0xFF5C5F77),
    selected: Color(0xFF8839EF),
    onSelected: Color(0xFFFFFFFF),
    accent: Color(0xFF8839EF),
    accentSoft: Color(0xFF7287FD),
    pink: Color(0xFFEA76CB),
    orange: Color(0xFFFE640B),
    yellow: Color(0xFFDF8E1D),
    banner: [Color(0xFF3B1D78), Color(0xFF6A2BD0), Color(0xFF8839EF), Color(0xFFEA76CB)],
    onBanner: Color(0xFFFFFFFF),
  );

  static const solarized = AppColors(
    brightness: Brightness.light,
    paper: Color(0xFFFDF6E3),
    surface: Color(0xFFF5EFDC),
    control: Color(0xFFEEE8D5),
    border: Color(0xFFDDD6C1),
    grid: Color(0xFFC9C4B2),
    ink: Color(0xFF073642),
    muted: Color(0xFF536970),
    selected: Color(0xFF1A6CA8),
    onSelected: Color(0xFFFDF6E3),
    accent: Color(0xFF268BD2),
    accentSoft: Color(0xFF2AA198),
    pink: Color(0xFFD33682),
    orange: Color(0xFFCB4B16),
    yellow: Color(0xFFB58900),
    banner: [Color(0xFF073642), Color(0xFF1B5E84), Color(0xFF1A6CA8), Color(0xFF2AA198)],
    onBanner: Color(0xFFFDF6E3),
  );

  static const dracula = AppColors(
    brightness: Brightness.dark,
    paper: Color(0xFF282A36),
    surface: Color(0xFF343746),
    control: Color(0xFF44475A),
    border: Color(0xFF4D5067),
    grid: Color(0xFF5A5E78),
    ink: Color(0xFFF8F8F2),
    muted: Color(0xFFB4B9D6),
    selected: Color(0xFFBD93F9),
    onSelected: Color(0xFF282A36),
    accent: Color(0xFFBD93F9),
    accentSoft: Color(0xFF8BE9FD),
    pink: Color(0xFFFF79C6),
    orange: Color(0xFFFFB86C),
    yellow: Color(0xFFF1FA8C),
    banner: [Color(0xFF3A3560), Color(0xFF6B4FA8), Color(0xFF7E57C2), Color(0xFFD6589F)],
    onBanner: Color(0xFFF8F8F2),
  );

  static const nord = AppColors(
    brightness: Brightness.dark,
    paper: Color(0xFF2E3440),
    surface: Color(0xFF3B4252),
    control: Color(0xFF434C5E),
    border: Color(0xFF4C566A),
    grid: Color(0xFF5E6A82),
    ink: Color(0xFFECEFF4),
    muted: Color(0xFFBAC4D4),
    selected: Color(0xFF88C0D0),
    onSelected: Color(0xFF2E3440),
    accent: Color(0xFF88C0D0),
    accentSoft: Color(0xFF81A1C1),
    pink: Color(0xFFB48EAD),
    orange: Color(0xFFD08770),
    yellow: Color(0xFFEBCB8B),
    banner: [Color(0xFF3B4252), Color(0xFF3F5E80), Color(0xFF4C6F96), Color(0xFF6FA3B5)],
    onBanner: Color(0xFFECEFF4),
  );

  static const gruvbox = AppColors(
    brightness: Brightness.dark,
    paper: Color(0xFF282828),
    surface: Color(0xFF32302F),
    control: Color(0xFF45403D),
    border: Color(0xFF504945),
    grid: Color(0xFF665C54),
    ink: Color(0xFFEBDBB2),
    muted: Color(0xFFBDAE93),
    selected: Color(0xFFFABD2F),
    onSelected: Color(0xFF282828),
    accent: Color(0xFF83A598),
    accentSoft: Color(0xFF8EC07C),
    pink: Color(0xFFD3869B),
    orange: Color(0xFFFE8019),
    yellow: Color(0xFFFABD2F),
    banner: [Color(0xFF4A1512), Color(0xFF9D0006), Color(0xFFAF3A03), Color(0xFFD79921)],
    onBanner: Color(0xFFFBF1C7),
  );

  bool get isDark => brightness == Brightness.dark;

  /// Behind logos in dark themes, because many logos are black.
  Color? get logoTile => isDark ? ink : null;

  /// A creator's brand color, lightened if it would disappear on a dark page.
  Color readable(Color brand) {
    if (!isDark) return brand;
    var color = brand;
    for (var share = 0.1; contrast(color, paper) < 3 && share <= 1; share += 0.1) {
      color = Color.lerp(brand, Colors.white, share)!;
    }
    return color;
  }

  /// White, or black on light brand colors. Dark themes lighten those, so black comes sooner.
  Color textOn(Color brand) =>
      brand.computeLuminance() <= (isDark ? 0.35 : 0.55) ? Colors.white : Colors.black;

  /// The WCAG contrast ratio, from 1 to 21.
  static double contrast(Color a, Color b) {
    final x = a.computeLuminance(), y = b.computeLuminance();
    return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
  }

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      brightness: t < 0.5 ? brightness : other.brightness,
      paper: mix(paper, other.paper),
      surface: mix(surface, other.surface),
      control: mix(control, other.control),
      border: mix(border, other.border),
      grid: mix(grid, other.grid),
      ink: mix(ink, other.ink),
      muted: mix(muted, other.muted),
      selected: mix(selected, other.selected),
      onSelected: mix(onSelected, other.onSelected),
      accent: mix(accent, other.accent),
      accentSoft: mix(accentSoft, other.accentSoft),
      pink: mix(pink, other.pink),
      orange: mix(orange, other.orange),
      yellow: mix(yellow, other.yellow),
      banner: [for (final (i, color) in banner.indexed) mix(color, other.banner[i])],
      onBanner: mix(onBanner, other.onBanner),
    );
  }
}

extension AppColorsContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

/// Serif headings, as on the site. `opsz` picks Newsreader's display cut.
TextStyle serif(double size, {double height = 1.1, Color? color}) => TextStyle(
  fontFamily: 'Newsreader',
  fontSize: size,
  height: height,
  letterSpacing: size * -0.02,
  color: color,
  fontVariations: [const FontVariation('wght', 420), FontVariation('opsz', size.clamp(6, 72))],
);

/// Digits that line up in columns.
const tabular = TextStyle(fontFeatures: [FontFeature.tabularFigures()]);

ThemeData buildTheme(AppColors colors) {
  final scheme = ColorScheme.fromSeed(
    seedColor: colors.accent,
    brightness: colors.brightness,
    primary: colors.selected,
    onPrimary: colors.onSelected,
    surface: colors.paper,
    onSurface: colors.ink,
    onSurfaceVariant: colors.muted,
    outline: colors.border,
    outlineVariant: colors.border,
  );
  // Tighter than Inter's default, to match the site's Suisse Intl.
  final base = TextStyle(fontFamily: 'Inter', color: colors.ink, letterSpacing: -0.15);
  return ThemeData(
    colorScheme: scheme,
    extensions: [colors],
    fontFamily: 'Inter',
    scaffoldBackgroundColor: colors.paper,
    splashFactory: NoSplash.splashFactory,
    highlightColor: colors.surface,
    dividerTheme: DividerThemeData(color: colors.border, thickness: 1, space: 1),
    textTheme: TextTheme(
      displayLarge: serif(48, height: 1),
      headlineLarge: serif(34),
      headlineMedium: serif(28),
      headlineSmall: serif(24),
      titleMedium: base.copyWith(fontSize: 16, fontWeight: FontWeight.w500),
      bodyLarge: base.copyWith(fontSize: 17, height: 1.45),
      bodyMedium: base.copyWith(fontSize: 15, height: 1.4),
      bodySmall: base.copyWith(fontSize: 13, height: 1.35, color: colors.muted),
      labelLarge: base.copyWith(fontSize: 14, fontWeight: FontWeight.w500),
      labelMedium: base.copyWith(fontSize: 12, fontWeight: FontWeight.w500),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: colors.paper,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
    ),
  );
}
