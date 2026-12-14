import 'package:material_ui/material_ui.dart';

import '../domain/models.dart' show AppLook;

/// Fresh, bright look (chosen December 2026): clear blue with a teal partner, white cards with a
/// thin edge, and a blue-to-teal "today" card. Works in light and dark. See DESIGN.md section 2.
const _seed = Color(0xFF1E4FD8); // clear blue
const _teal = Color(0xFF0E7C8C);

ThemeData buildTheme(Brightness brightness, {bool highContrast = false, AppLook look = AppLook.standard}) {
  final dark = brightness == Brightness.dark;
  final kids = look == AppLook.kids;
  final easy = look == AppLook.easyRead;
  // Easy-to-read gets stronger contrast even without the High contrast switch.
  final contrast = highContrast ? 1.0 : (easy ? 0.5 : 0.0);
  final teal = ColorScheme.fromSeed(
    seedColor: _teal,
    brightness: brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    contrastLevel: contrast,
  );
  final scheme = ColorScheme.fromSeed(
    seedColor: _seed,
    brightness: brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    contrastLevel: contrast,
  ).copyWith(
    tertiary: teal.primary,
    onTertiary: teal.onPrimary,
    tertiaryContainer: teal.primaryContainer,
    onTertiaryContainer: teal.onPrimaryContainer,
  );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true, brightness: brightness);
  final text = base.textTheme;
  final cardRadius = kids ? 32.0 : 24.0;
  final buttonRadius = kids ? 30.0 : 18.0;
  final radius = BorderRadius.circular(cardRadius);
  final cardColor = dark ? scheme.surfaceContainerLow : scheme.surfaceContainerLowest;
  final cardEdge = BorderSide(
    color: easy || highContrast ? scheme.outline : scheme.outlineVariant.withValues(alpha: dark ? 0.6 : 1),
    width: easy ? 2 : 1,
  );
  final hero = HeroColors.forLook(look, dark: dark, highContrast: highContrast);

  return base.copyWith(
    extensions: [hero],
    scaffoldBackgroundColor: scheme.surface,
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(fontWeight: FontWeight.w600, letterSpacing: -0.5),
      headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w600),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge?.copyWith(color: scheme.onSurface, fontWeight: FontWeight.w600),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: cardColor,
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(borderRadius: radius, side: cardEdge),
      clipBehavior: Clip.antiAlias,
    ),
    listTileTheme: ListTileThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 56),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(buttonRadius)),
        textStyle: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(buttonRadius)),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kids ? 20 : 12)),
      side: BorderSide(color: scheme.outlineVariant),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: cardColor,
      surfaceTintColor: Colors.transparent,
      indicatorColor: kids ? hero.accentContainer : scheme.secondaryContainer,
      elevation: 0,
      height: 72,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    dividerTheme: DividerThemeData(color: scheme.outlineVariant.withValues(alpha: 0.5), space: 24),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      linearTrackColor: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
    ),
    expansionTileTheme: const ExpansionTileThemeData(shape: Border(), collapsedShape: Border()),
  );
}

/// Colours of the big "today" card on the Today tab: a blue-to-teal gradient with a white
/// button, a solid deep blue for easy-to-read and high contrast, and a sunny yellow button for kids.
/// Fixed values (like [DemoPalette]); each pair is checked to keep text at 4.5:1 or better.
@immutable
class HeroColors extends ThemeExtension<HeroColors> {
  const HeroColors({
    required this.start,
    required this.end,
    required this.onHero,
    required this.button,
    required this.onButton,
    required this.accentContainer,
  });

  factory HeroColors.forLook(AppLook look, {required bool dark, required bool highContrast}) {
    if (highContrast || look == AppLook.easyRead) {
      final solid = highContrast ? const Color(0xFF0D2A75) : const Color(0xFF123A9C);
      return HeroColors(
        start: solid,
        end: solid,
        onHero: Colors.white,
        button: Colors.white,
        onButton: const Color(0xFF0D2A75),
        accentContainer: const Color(0xFFFFE08A),
      );
    }
    final kids = look == AppLook.kids;
    return HeroColors(
      start: kids ? const Color(0xFF3B5BDB) : (dark ? const Color(0xFF1A43B8) : const Color(0xFF1E4FD8)),
      end: dark ? const Color(0xFF0A6270) : _teal,
      onHero: Colors.white,
      button: kids ? const Color(0xFFFFD43B) : (dark ? const Color(0xFFE8EFFF) : Colors.white),
      onButton: kids ? const Color(0xFF2B2000) : const Color(0xFF123A9C),
      accentContainer: dark ? const Color(0xFF5C4600) : const Color(0xFFFFE08A),
    );
  }

  final Color start;
  final Color end;
  final Color onHero;
  final Color button;
  final Color onButton;

  /// Kids' highlight (sunny yellow) behind the selected tab.
  final Color accentContainer;

  LinearGradient get gradient =>
      LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [start, end]);

  @override
  HeroColors copyWith({Color? start, Color? end, Color? onHero, Color? button, Color? onButton, Color? accentContainer}) =>
      HeroColors(
        start: start ?? this.start,
        end: end ?? this.end,
        onHero: onHero ?? this.onHero,
        button: button ?? this.button,
        onButton: onButton ?? this.onButton,
        accentContainer: accentContainer ?? this.accentContainer,
      );

  @override
  HeroColors lerp(HeroColors? other, double t) => other == null
      ? this
      : HeroColors(
          start: Color.lerp(start, other.start, t)!,
          end: Color.lerp(end, other.end, t)!,
          onHero: Color.lerp(onHero, other.onHero, t)!,
          button: Color.lerp(button, other.button, t)!,
          onButton: Color.lerp(onButton, other.onButton, t)!,
          accentContainer: Color.lerp(accentContainer, other.accentContainer, t)!,
        );
}

extension HeroColorsOf on BuildContext {
  HeroColors get hero =>
      Theme.of(this).extension<HeroColors>() ??
      HeroColors.forLook(AppLook.standard, dark: Theme.of(this).brightness == Brightness.dark, highContrast: false);
}

/// Fixed colours for the exercise demos: a glowing, see-through blue body on a
/// dark blue grid, with the skeleton and joints drawn on top. The user chose
/// this look (December 2026); it is the same in light and dark mode, so these
/// are the one place outside QR codes where colours are fixed. See DESIGN.md.
abstract final class DemoPalette {
  static const backgroundCentre = Color(0xFF173A8C);
  static const backgroundEdge = Color(0xFF0B1D4A);
  static const grid = Color(0x2478AAFF);
  static const floor = Color(0x8096BEFF);
  static const fillTop = Color(0xFF78AFFF);
  static const fillBottom = Color(0xFF285ADC);
  static const innerLine = Color(0xFFC8E1FF);
  static const edge = Color(0xFFCFE3FF);
  static const glow = Color(0xFF5AA0FF);
  static const bone = Color(0xEBEBF5FF);
  static const joint = Color(0xFFFF4D6D);
  static const jointRing = Color(0xFFFFFFFF);
  static const kit = Color(0xFFDCE9FF);
  static const band = Color(0xFFFFC857);
}
