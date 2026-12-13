import 'package:material_ui/material_ui.dart';

/// Corner radii. See `docs/DESIGN.md` §3.2 and "Visual language v2".
///
/// Radii are *geometry*, not paint: feature code pairs a token with
/// `MoriShape` (`lib/app/theme/mori_shape.dart`) so every corner is drawn with
/// continuous (superellipse) curvature. The `*All` [BorderRadius] constants
/// below remain only for the few framework APIs that still take a
/// [BorderRadius] (for example the focus-ring painter and menu insets); they
/// are not a licence to draw circular corners by hand in widgets.
abstract final class MoriRadii {
  static const double xs = 6;
  static const double sm = 8;
  static const double md = 10;
  static const double lg = 12;
  static const double xl = 16;
  static const double xxl = 22;
  static const double full = 999;

  // ── v2 semantic roles (Visual language v2) ───────────────────────────────
  /// Controls: buttons, fields, segmented segments.
  static const double control = sm;

  /// Cards and large surfaces.
  static const double card = 14;

  /// Book covers. 11 sits inside the approved 10–12 band.
  static const double cover = 11;

  /// Sheets (and the legacy dialog role that shares its size).
  static const double sheet = xl;

  /// Menus and their items.
  static const double menu = md;

  /// Fully rounded pills.
  static const double pill = full;

  static const BorderRadius xsAll = BorderRadius.all(Radius.circular(xs));
  static const BorderRadius smAll = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdAll = BorderRadius.all(Radius.circular(md));
  static const BorderRadius lgAll = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius xlAll = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius xxlAll = BorderRadius.all(Radius.circular(xxl));
  static const BorderRadius fullAll = BorderRadius.all(Radius.circular(full));

  static const BorderRadius controlAll = smAll;
  static const BorderRadius cardAll = BorderRadius.all(Radius.circular(card));
  static const BorderRadius coverAll = BorderRadius.all(Radius.circular(cover));
  static const BorderRadius sheetAll = xlAll;
  static const BorderRadius menuAll = mdAll;
  static const BorderRadius pillAll = fullAll;
}
