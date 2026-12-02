import 'package:material_ui/material_ui.dart';

/// Type scale. See `docs/DESIGN.md` §4.
///
/// Sizes are fixed tokens; weight 550 is not a valid [FontWeight], so card titles use
/// w500 and section titles use w600 to preserve the intended gap.
///
/// Geist / Geist Mono are not bundled yet (CHANGELOG 0.2.0). Naming them here is safe:
/// Flutter falls back to the platform default until the font files are added, so the
/// scale is already correct and bundling later needs no code change.
abstract final class MoriType {
  static const String sansFamily = 'Geist';
  static const String monoFamily = 'Geist Mono';

  /// Minimum legal text size. See `docs/DESIGN.md` §4.
  static const double captionSize = 12;

  static TextTheme textTheme(Color color) => TextTheme(
    displayLarge: TextStyle(
      fontFamily: sansFamily,
      fontSize: 32,
      height: 38 / 32,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.4,
      color: color,
    ),
    headlineMedium: TextStyle(
      fontFamily: sansFamily,
      fontSize: 26,
      height: 32 / 26,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.3,
      color: color,
    ),
    titleMedium: TextStyle(
      fontFamily: sansFamily,
      fontSize: 18,
      height: 24 / 18,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.2,
      color: color,
    ),
    titleSmall: TextStyle(
      fontFamily: sansFamily,
      fontSize: 15,
      height: 20 / 15,
      fontWeight: FontWeight.w500,
      letterSpacing: -0.1,
      color: color,
    ),
    bodyMedium: TextStyle(
      fontFamily: sansFamily,
      fontSize: 14,
      height: 21 / 14,
      fontWeight: FontWeight.w400,
      color: color,
    ),
    bodySmall: TextStyle(
      fontFamily: sansFamily,
      fontSize: 13,
      height: 19 / 13,
      fontWeight: FontWeight.w400,
      color: color,
    ),
    labelSmall: TextStyle(
      fontFamily: sansFamily,
      fontSize: captionSize,
      height: 16 / 12,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.1,
      color: color,
    ),
    labelMedium: TextStyle(
      fontFamily: monoFamily,
      fontSize: 12,
      height: 16 / 12,
      fontWeight: FontWeight.w500,
      color: color,
    ),
  );
}
