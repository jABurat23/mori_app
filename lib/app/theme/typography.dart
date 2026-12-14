import 'package:material_ui/material_ui.dart';

/// Type scale. See `docs/DESIGN.md` §4 and "Visual language v2".
///
/// Geist and Geist Mono are bundled as asset fonts in v0.8.0 (see `pubspec.yaml`
/// and `assets/fonts/OFL.txt`); the Windows system stack stays as an explicit
/// fallback so a missing font file degrades to Segoe UI instead of a default.
///
/// Tracking rules after v2: the only styles allowed positive letter-spacing are
/// the MORI wordmark (set inline in the sidebar) and [sectionLabel]. Body and
/// caption styles carry normal tracking.
abstract final class MoriType {
  static const String sansFamily = 'Geist';
  static const String monoFamily = 'Geist Mono';

  /// Windows fallback stack, consulted when a Geist face is unavailable.
  static const List<String> sansFallback = <String>[
    'Segoe UI',
    'Tahoma',
    'sans-serif',
  ];

  static const List<String> monoFallback = <String>[
    'Cascadia Mono',
    'Consolas',
    'monospace',
  ];

  /// Minimum legal text size. See `docs/DESIGN.md` §4.
  static const double captionSize = 12;

  /// Page title: 26/700, tracking −0.02em (= −0.52px at this size).
  static const double pageTitleSize = 26;
  static const double pageTitleTracking = -0.52;

  /// Section label: 11/600 uppercase, tracking +0.08em (= +0.88px).
  static const double sectionLabelSize = 11;
  static const double sectionLabelTracking = 0.88;

  static TextStyle pageTitle(Color color) => TextStyle(
    fontFamily: sansFamily,
    fontFamilyFallback: sansFallback,
    fontSize: pageTitleSize,
    height: 32 / pageTitleSize,
    fontWeight: FontWeight.w700,
    letterSpacing: pageTitleTracking,
    color: color,
  );

  static TextStyle sectionLabel(Color color) => TextStyle(
    fontFamily: sansFamily,
    fontFamilyFallback: sansFallback,
    fontSize: sectionLabelSize,
    height: 14 / sectionLabelSize,
    fontWeight: FontWeight.w600,
    letterSpacing: sectionLabelTracking,
    color: color,
  );

  static TextStyle _sans(
    Color color, {
    required double size,
    required double lineHeight,
    required FontWeight weight,
    double letterSpacing = 0,
  }) => TextStyle(
    fontFamily: sansFamily,
    fontFamilyFallback: sansFallback,
    fontSize: size,
    height: lineHeight / size,
    fontWeight: weight,
    letterSpacing: letterSpacing,
    color: color,
  );

  static TextTheme textTheme(Color color) => TextTheme(
    displayLarge: _sans(
      color,
      size: 32,
      lineHeight: 38,
      weight: FontWeight.w600,
      letterSpacing: -0.4,
    ),
    headlineMedium: pageTitle(color),
    titleMedium: _sans(
      color,
      size: 18,
      lineHeight: 24,
      weight: FontWeight.w600,
      letterSpacing: -0.2,
    ),
    titleSmall: _sans(
      color,
      size: 15,
      lineHeight: 20,
      weight: FontWeight.w500,
      letterSpacing: -0.1,
    ),
    bodyMedium: _sans(color, size: 14, lineHeight: 21, weight: FontWeight.w400),
    // v2 body is 13/400 with normal tracking.
    bodySmall: _sans(color, size: 13, lineHeight: 19, weight: FontWeight.w400),
    labelSmall: _sans(
      color,
      size: captionSize,
      lineHeight: 16,
      weight: FontWeight.w500,
    ),
    labelMedium: TextStyle(
      fontFamily: monoFamily,
      fontFamilyFallback: monoFallback,
      fontSize: 12,
      height: 16 / 12,
      fontWeight: FontWeight.w500,
      color: color,
    ),
  );
}
