import 'package:material_ui/material_ui.dart';

import '../../app/theme/mori_colors.dart';
import '../../app/theme/mori_shape.dart';

/// The focus-visible ring from `docs/DESIGN.md` §8.
///
/// A 2px ring sitting 2px outside the child's bounds. The 4px of padding is always
/// reserved — even when unfocused — so gaining focus never shifts a row of items, and it
/// puts the ring inside the parent's hit box instead of letting a `ClipRect` eat it.
///
/// The ring is painted, not laid out: a `Border` would either sit on the edge (not
/// offset) or change the child's size when focus arrives.
class MoriFocusRing extends StatelessWidget {
  const MoriFocusRing({
    super.key,
    required this.visible,
    required this.borderRadius,
    required this.child,
  });

  /// Space reserved around [child] for the ring. Always applied.
  static const double padding = 4;

  /// Distance between the child's bounds and the ring's inner edge.
  static const double gap = 2;

  static const double thickness = 2;

  /// Only true for keyboard focus. Pointer focus must not draw a ring — §8 is explicit
  /// that rings are `focus-visible` only.
  final bool visible;

  /// The child's corner radius; the ring follows it.
  final BorderRadius borderRadius;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(padding),
      child: CustomPaint(
        foregroundPainter: visible
            ? _RingPainter(
                color: Theme.of(context).mori.focusRing,
                borderRadius: borderRadius,
              )
            : null,
        child: child,
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.color, required this.borderRadius});

  final Color color;
  final BorderRadius borderRadius;

  @override
  void paint(Canvas canvas, Size size) {
    final inset = MoriFocusRing.gap + MoriFocusRing.thickness / 2;
    final rect = Rect.fromLTWH(
      -inset,
      -inset,
      size.width + inset * 2,
      size.height + inset * 2,
    );
    final grown = _grow(borderRadius, inset);
    // Continuous corners (v2): the ring follows the same superellipse as the
    // surface it rings, grown by the gap — not a circular arc.
    final shape = MoriShape.fromBorderRadius(grown);
    canvas.drawPath(
      shape.getOuterPath(rect),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = MoriFocusRing.thickness,
    );
  }

  static BorderRadius _grow(BorderRadius radius, double amount) {
    Radius grow(Radius r) => Radius.circular(r.x + amount);
    return BorderRadius.only(
      topLeft: grow(radius.topLeft),
      topRight: grow(radius.topRight),
      bottomLeft: grow(radius.bottomLeft),
      bottomRight: grow(radius.bottomRight),
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.borderRadius != borderRadius;
}
