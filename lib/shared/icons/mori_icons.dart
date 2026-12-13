import 'package:material_ui/material_ui.dart';

/// The Phosphor glyphs MORI uses.
///
/// Phosphor ships as `phosphor_flutter`, but that package subclasses `IconData` — and
/// Flutter 3.50 made `IconData` a `final class` with `@RecordUse`, so the package no
/// longer compiles at all (its last release was May 2024). Rather than depend on a dead
/// package or fall back to Material's icon set, the two font weights MORI actually needs
/// are vendored under `assets/fonts/` and the constants are declared here.
///
/// This is also the only file allowed to name a Phosphor code point. Adding an icon
/// means adding it here, not reaching into the font.
///
/// Fonts: Phosphor Icons, MIT licence — see `assets/fonts/PHOSPHOR-LICENSE.txt`.
abstract final class MoriIcons {
  static const String _regular = 'PhosphorRegular';
  static const String _fill = 'PhosphorFill';

  /// Filled variants are used only for the *selected* sidebar destination, so the
  /// selected state reads as a weight change rather than a colour change alone
  /// (`docs/DESIGN.md` §10).
  static const IconData home = IconData(
    0xe2c2,
    fontFamily: _regular,
    matchTextDirection: true,
  );
  static const IconData homeFill = IconData(
    0xe2c2,
    fontFamily: _fill,
    matchTextDirection: true,
  );

  static const IconData library = IconData(
    0xe758,
    fontFamily: _regular,
    matchTextDirection: true,
  );
  static const IconData libraryFill = IconData(
    0xe758,
    fontFamily: _fill,
    matchTextDirection: true,
  );

  static const IconData browse = IconData(
    0xe1c8,
    fontFamily: _regular,
    matchTextDirection: true,
  );
  static const IconData browseFill = IconData(
    0xe1c8,
    fontFamily: _fill,
    matchTextDirection: true,
  );

  static const IconData updates = IconData(
    0xe094,
    fontFamily: _regular,
    matchTextDirection: true,
  );
  static const IconData updatesFill = IconData(
    0xe094,
    fontFamily: _fill,
    matchTextDirection: true,
  );

  static const IconData history = IconData(
    0xe1a0,
    fontFamily: _regular,
    matchTextDirection: true,
  );
  static const IconData historyFill = IconData(
    0xe1a0,
    fontFamily: _fill,
    matchTextDirection: true,
  );

  static const IconData settings = IconData(
    0xe272,
    fontFamily: _regular,
    matchTextDirection: true,
  );
  static const IconData settingsFill = IconData(
    0xe272,
    fontFamily: _fill,
    matchTextDirection: true,
  );

  static const IconData caretDoubleLeft = IconData(
    0xe128,
    fontFamily: _regular,
    matchTextDirection: true,
  );
  static const IconData caretDoubleRight = IconData(
    0xe12a,
    fontFamily: _regular,
    matchTextDirection: true,
  );

  static const IconData bookmarkSimple = IconData(
    0xe0ea,
    fontFamily: _regular,
    matchTextDirection: true,
  );

  // ── Visual language v2 controls ──────────────────────────────────────────
  // Codepoints cross-checked against phosphor_flutter 2.1.0's generated
  // constants (magnifyingGlass/x/check/caretDown/star) and verified present
  // in the vendored fonts' cmaps.
  static const IconData magnifyingGlass = IconData(
    0xe30c,
    fontFamily: _regular,
    matchTextDirection: true,
  );

  static const IconData x = IconData(
    0xe4f6,
    fontFamily: _regular,
    matchTextDirection: true,
  );

  static const IconData xCircle = IconData(
    0xe4f8,
    fontFamily: _regular,
    matchTextDirection: true,
  );

  static const IconData check = IconData(
    0xe182,
    fontFamily: _regular,
    matchTextDirection: true,
  );

  static const IconData caretDown = IconData(
    0xe136,
    fontFamily: _regular,
    matchTextDirection: true,
  );

  static const IconData star = IconData(
    0xe46a,
    fontFamily: _regular,
    matchTextDirection: true,
  );

  static const IconData starFill = IconData(
    0xe46a,
    fontFamily: _fill,
    matchTextDirection: true,
  );

  static const IconData folderOpen = IconData(
    0xe256,
    fontFamily: _regular,
    matchTextDirection: true,
  );
}
