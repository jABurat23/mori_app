import 'package:material_ui/material_ui.dart';

import 'radii.dart';

/// MORI's continuous-corner shape (Visual language v2, step 2).
///
/// Flutter 3.50.1 ships [RoundedSuperellipseBorder] in `src/painting`, exported
/// through `painting.dart` → `widgets.dart` → `material_ui`, so MORI uses the
/// SDK shape directly instead of vendoring a superellipse path or falling back
/// to `ContinuousRectangleBorder`. Every cover, card, button, field and sheet
/// takes its radius from [MoriRadii] and its curve from here.
abstract final class MoriShape {
  /// A continuous-corner border of [radius] logical pixels.
  static RoundedSuperellipseBorder r(
    double radius, {
    BorderSide side = BorderSide.none,
  }) => RoundedSuperellipseBorder(
    borderRadius: BorderRadius.circular(radius),
    side: side,
  );

  /// A continuous-corner border from an existing [BorderRadiusGeometry].
  static RoundedSuperellipseBorder fromBorderRadius(
    BorderRadiusGeometry radius, {
    BorderSide side = BorderSide.none,
  }) => RoundedSuperellipseBorder(borderRadius: radius, side: side);

  /// Alias kept for call sites that read better as "all corners".
  static RoundedSuperellipseBorder all(
    double radius, {
    BorderSide side = BorderSide.none,
  }) => r(radius, side: side);

  /// Fully continuous pill.
  static RoundedSuperellipseBorder pill({BorderSide side = BorderSide.none}) =>
      r(MoriRadii.pill, side: side);

  // ── Semantic roles ───────────────────────────────────────────────────────
  static RoundedSuperellipseBorder control({
    BorderSide side = BorderSide.none,
  }) => r(MoriRadii.control, side: side);

  static RoundedSuperellipseBorder card({BorderSide side = BorderSide.none}) =>
      r(MoriRadii.card, side: side);

  static RoundedSuperellipseBorder cover({BorderSide side = BorderSide.none}) =>
      r(MoriRadii.cover, side: side);

  static RoundedSuperellipseBorder sheet({BorderSide side = BorderSide.none}) =>
      r(MoriRadii.sheet, side: side);

  static RoundedSuperellipseBorder menu({BorderSide side = BorderSide.none}) =>
      r(MoriRadii.menu, side: side);

  /// A [ShapeDecoration] in this shape — the continuous-corner replacement for
  /// a `BoxDecoration` with a circular `borderRadius`.
  static ShapeDecoration decoration({
    required Color color,
    required double radius,
    BorderSide side = BorderSide.none,
  }) => ShapeDecoration(
    color: color,
    shape: RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(radius),
      side: side,
    ),
  );

  /// A [ShapeDecoration] for a semantic radius role.
  static ShapeDecoration roleDecoration({
    required Color color,
    required RoundedSuperellipseBorder shape,
  }) => ShapeDecoration(color: color, shape: shape);
}
