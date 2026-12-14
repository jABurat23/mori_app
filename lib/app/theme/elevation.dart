import 'package:material_ui/material_ui.dart';

import 'mori_colors.dart';

/// Elevation levels for Visual language v2: `e0`–`e2` plus `sheet`.
///
/// Light theme: soft *layered* shadows (a tight contact shadow under a wider,
/// fainter ambient one) so a raised surface reads as lit paper, not a sticker.
/// Dark theme: shadows are halved and the surface leans on its border and a
/// 1px top highlight instead — a big soft shadow on Deep Moss reads as a hole.
enum MoriElevationLevel { e0, e1, e2, sheet }

abstract final class MoriElevation {
  /// Physical elevation in logical pixels for `PhysicalModel`/`Material`.
  static double value(MoriElevationLevel level) => switch (level) {
    MoriElevationLevel.e0 => 0,
    MoriElevationLevel.e1 => 1,
    MoriElevationLevel.e2 => 6,
    MoriElevationLevel.sheet => 16,
  };

  /// Layered shadows for [level] in [colors]. Empty for `e0`.
  static List<BoxShadow> shadows(
    MoriElevationLevel level,
    MoriColors colors, {
    required Brightness brightness,
  }) {
    if (level == MoriElevationLevel.e0) {
      return const <BoxShadow>[];
    }
    final dark = brightness == Brightness.dark;
    final ink = colors.shadow;
    final scale = dark ? 0.5 : 1.0;
    List<BoxShadow> layered(
      double contactDy,
      double contactAlpha,
      double ambientDy,
      double ambientBlur,
      double ambientAlpha,
    ) {
      return <BoxShadow>[
        BoxShadow(
          color: ink.withValues(alpha: contactAlpha * scale),
          offset: Offset(0, contactDy),
          blurRadius: 2,
        ),
        BoxShadow(
          color: ink.withValues(alpha: ambientAlpha * scale),
          offset: Offset(0, ambientDy),
          blurRadius: ambientBlur,
        ),
      ];
    }

    return switch (level) {
      MoriElevationLevel.e0 => const <BoxShadow>[],
      MoriElevationLevel.e1 => layered(1, 0.06, 4, 12, 0.04),
      MoriElevationLevel.e2 => layered(2, 0.08, 8, 24, 0.10),
      MoriElevationLevel.sheet => layered(4, 0.10, 16, 48, 0.16),
    };
  }

  /// The border a surface at [level] draws on itself. Sheets always carry one;
  /// lower levels only in dark, where shadow alone cannot separate the surface.
  static BorderSide side(MoriElevationLevel level, MoriColors colors) {
    final darkEnough = level == MoriElevationLevel.sheet;
    if (darkEnough) {
      return BorderSide(color: colors.borderStrong);
    }
    return BorderSide(color: colors.border);
  }

  /// Colour of the 1px top highlight. Meaningful only in dark; light surfaces
  /// get their separation from shadow.
  static Color topHighlight(MoriColors colors, Brightness brightness) {
    if (brightness != Brightness.dark) {
      return colors.highlight.withValues(alpha: 0);
    }
    return colors.highlight.withValues(alpha: 0.14);
  }
}
