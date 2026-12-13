import 'package:material_ui/material_ui.dart';

import '../../app/theme/elevation.dart';
import '../../app/theme/mori_colors.dart';
import '../../app/theme/mori_shape.dart';
import '../../app/theme/radii.dart';

/// A raised continuous-corner surface (Visual language v2).
///
/// Used by the Continue Reading cards and as the sheet panel's material. The
/// corner is a real superellipse ([MoriShape]), the elevation is the token
/// level's layered shadow in light and border + top highlight in dark —
/// [Material] gives both from one shape.
class MoriSurface extends StatelessWidget {
  const MoriSurface({
    super.key,
    required this.child,
    this.radius = MoriRadii.card,
    this.padding,
    this.elevation = MoriElevationLevel.e1,
    this.color,
    this.border,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final MoriElevationLevel elevation;

  /// Defaults to `surfaceRaised`.
  final Color? color;

  /// Defaults to the elevation level's token border.
  final BorderSide? border;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.mori;
    final brightness = theme.brightness;
    final side = border ?? MoriElevation.side(elevation, colors);
    final shape = MoriShape.r(radius, side: side);
    final highlight = MoriElevation.topHighlight(colors, brightness);

    Widget content = child;
    if (padding != null) {
      content = Padding(padding: padding!, child: content);
    }
    if (brightness == Brightness.dark && elevation != MoriElevationLevel.e0) {
      // The dark sheet/card treatment: a 1px top highlight inside the border,
      // so the surface separates without a heavy shadow.
      content = Stack(
        children: <Widget>[
          content,
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 1,
            child: IgnorePointer(child: ColoredBox(color: highlight)),
          ),
        ],
      );
    }

    return Material(
      shape: shape,
      elevation: MoriElevation.value(elevation),
      shadowColor: colors.shadow.withValues(
        alpha: brightness == Brightness.dark ? 0.45 : 0.18,
      ),
      color: color ?? colors.surfaceRaised,
      clipBehavior: Clip.antiAlias,
      child: content,
    );
  }
}

/// Card alias: a [MoriSurface] with card defaults. Exists so call sites read as
/// cards while the geometry stays in one widget.
class MoriCard extends MoriSurface {
  const MoriCard({
    super.key,
    required super.child,
    super.radius = MoriRadii.card,
    super.padding,
    super.elevation,
    super.color,
    super.border,
  });
}
