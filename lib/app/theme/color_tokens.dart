import 'package:material_ui/material_ui.dart';

/// The raw MORI palette.
///
/// **This is the only file in the project allowed to contain literal colour values.**
/// Everything else resolves colours through [MoriColors] on the [Theme]. See
/// `docs/DESIGN.md` §2.
abstract final class MoriPalette {
  // ── Light ────────────────────────────────────────────────────────────────
  static const paper = Color(0xFFF3EEE5);
  static const linen = Color(0xFFE7DFD2);
  static const whiteSurface = Color(0xFFFAF8F3);
  static const forestInk = Color(0xFF343A32);

  /// Decorative only — 4.29:1 on [paper]. Never text.
  static const sage = Color(0xFF68745C);

  /// Text-safe partner of [sage]. 4.73:1 on [paper].
  static const sageInk = Color(0xFF606C55);

  /// Decorative only — 2.97:1 on [paper]. Never text.
  static const terracotta = Color(0xFFB77D62);

  /// Text-safe partner of [terracotta]. 4.90:1 on [paper].
  static const terracottaInk = Color(0xFF8F5A42);

  /// Borders and dividers only — 1.61:1 on [paper].
  static const stone = Color(0xFFC8BDAA);

  // Light derivations, defined once so the theme does not invent colours ad hoc.
  static const lightSurfaceHover = Color(0xFFEDE7DB);
  static const lightSurfaceSelected = Color(0xFFE2DCCD);
  static const lightBorder = Color(0xFFD8CFBF);
  static const lightOnSurfaceSubtle = Color(0xFF8A8272);
  static const lightAccentSubtle = Color(0xFFDCE1D2);
  static const lightFocusRing = Color(0xFF3D6B4F);

  // ── Dark ─────────────────────────────────────────────────────────────────
  static const deepMoss = Color(0xFF22251F);
  static const darkSurface = Color(0xFF2D3129);
  static const elevated = Color(0xFF363B32);
  static const warmText = Color(0xFFEAE5DA);
  static const mutedText = Color(0xFFB7B6A9);
  static const darkAccent = Color(0xFFA4AF8E);
  static const darkBorder = Color(0xFF454A40);

  static const darkSurfaceSunken = Color(0xFF1C1F1A);
  static const darkSurfaceSelected = Color(0xFF3C4238);
  static const darkBorderStrong = Color(0xFF565C50);
  static const darkDanger = Color(0xFFD08F74);
}
