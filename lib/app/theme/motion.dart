import 'package:material_ui/material_ui.dart';

/// Motion tokens. See `docs/DESIGN.md` §6.
///
/// Exit is always faster than enter. Animate transform/opacity, never width/height of
/// text-bearing boxes. Gesture-driven motion must use a spring, not a curve.
abstract final class MoriMotion {
  // ── Durations ────────────────────────────────────────────────────────────
  static const Duration hover = Duration(milliseconds: 100);
  static const Duration press = Duration(milliseconds: 90);
  static const Duration control = Duration(milliseconds: 160);
  static const Duration focusRing = Duration(milliseconds: 120);
  static const Duration sidebar = Duration(milliseconds: 220);
  static const Duration route = Duration(milliseconds: 240);
  static const Duration dialogIn = Duration(milliseconds: 260);
  static const Duration dialogOut = Duration(milliseconds: 180);
  static const Duration readerControls = Duration(milliseconds: 180);
  static const Duration toastIn = Duration(milliseconds: 200);
  static const Duration toastOut = Duration(milliseconds: 160);

  /// Sheet enter (v2): fade + 8px slide, at most 200ms; zero under reduced motion.
  static const Duration sheetIn = Duration(milliseconds: 200);
  static const Duration sheetOut = Duration(milliseconds: 160);

  // ── Curves ───────────────────────────────────────────────────────────────
  /// Default for state changes and panels.
  static const Curve standard = Cubic(0.32, 0.72, 0, 1);

  /// Enters: routes, dialogs, sheets. Decelerates hard.
  static const Curve enter = Cubic(0.22, 1, 0.36, 1);

  /// Exits. Accelerates away.
  static const Curve exit = Cubic(0.4, 0, 1, 1);

  static const Curve hoverCurve = Curves.easeOut;

  /// For gesture-driven motion that can be interrupted mid-flight.
  static const SpringDescription spring = SpringDescription(
    mass: 1,
    stiffness: 380,
    damping: 34,
  );
}
