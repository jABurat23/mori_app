import 'package:material_ui/material_ui.dart';

/// Corner radii. See `docs/DESIGN.md` §3.2.
///
/// MORI uses **continuous (superellipse) corners**, not circular arcs. Flutter's
/// [BorderRadius] draws circular arcs, so these constants are a stopgap: every use
/// goes through [MoriRadii] so that swapping in a continuous-corner [ShapeBorder]
/// later is a single-file change. See `docs/DESIGN.md` §3.1 and the open item there.
abstract final class MoriRadii {
  static const double xs = 6;
  static const double sm = 8;
  static const double md = 10;
  static const double lg = 12;
  static const double xl = 16;
  static const double xxl = 22;
  static const double full = 999;

  static const BorderRadius xsAll = BorderRadius.all(Radius.circular(xs));
  static const BorderRadius smAll = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdAll = BorderRadius.all(Radius.circular(md));
  static const BorderRadius lgAll = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius xlAll = BorderRadius.all(Radius.circular(xl));
  static const BorderRadius xxlAll = BorderRadius.all(Radius.circular(xxl));
  static const BorderRadius fullAll = BorderRadius.all(Radius.circular(full));
}
