import 'package:material_ui/material_ui.dart';

import '../../../app/theme/mori_colors.dart';
import '../../../app/theme/motion.dart';
import '../../../app/theme/spacing.dart';
import '../../../shared/widgets/mori_focus_ring.dart';

/// The four glyphs a Windows caption button can show.
///
/// Windows-style horizontal bar / square / cross, not macOS traffic lights — see
/// `docs/DESIGN.md` §1.
enum MoriCaptionGlyph { minimize, maximize, restore, close }

/// The glyph for the maximize/restore caption button in a given window state.
///
/// Extracted from `WindowControls` so the state→glyph mapping is unit-testable
/// without a native window: maximized shows restore, anything else maximize.
MoriCaptionGlyph captionGlyphForMaximized(bool isMaximized) =>
    isMaximized ? MoriCaptionGlyph.restore : MoriCaptionGlyph.maximize;

/// A single window caption button.
///
/// Hover fills the whole button and the close button turns `danger` on hover, which is
/// the Windows convention. The focus ring is drawn *inside* the button rather than offset
/// outside it, because the right-hand button touches the window edge and an offset ring
/// would be clipped by the frame.
class MoriCaptionButton extends StatefulWidget {
  const MoriCaptionButton({
    super.key,
    required this.glyph,
    required this.tooltip,
    this.onPressed,
    this.destructive = false,
  });

  final MoriCaptionGlyph glyph;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool destructive;

  @override
  State<MoriCaptionButton> createState() => _MoriCaptionButtonState();
}

class _MoriCaptionButtonState extends State<MoriCaptionButton> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  bool get _enabled => widget.onPressed != null;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;

    final Color background;
    final Color foreground;
    if (!_enabled) {
      background = Colors.transparent;
      foreground = colors.onSurfaceSubtle.withValues(alpha: 0.4);
    } else if (widget.destructive && (_hovered || _pressed)) {
      background = _pressed
          ? Color.alphaBlend(
              colors.onDanger.withValues(alpha: 0.12),
              colors.danger,
            )
          : colors.danger;
      foreground = colors.onDanger;
    } else if (_pressed) {
      background = colors.surfaceSelected;
      foreground = colors.onSurface;
    } else if (_hovered) {
      background = colors.surfaceHover;
      foreground = colors.onSurface;
    } else {
      background = Colors.transparent;
      foreground = colors.onSurfaceMuted;
    }

    return Tooltip(
      message: widget.tooltip,
      child: Semantics(
        button: true,
        enabled: _enabled,
        label: widget.tooltip,
        child: FocusableActionDetector(
          enabled: _enabled,
          mouseCursor: _enabled
              ? SystemMouseCursors.click
              : SystemMouseCursors.basic,
          onShowHoverHighlight: (value) {
            if (value != _hovered) {
              setState(() => _hovered = value);
            }
          },
          onShowFocusHighlight: (value) {
            if (value != _focused) {
              setState(() => _focused = value);
            }
          },
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (intent) {
                if (_enabled) {
                  widget.onPressed!();
                }
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onPressed,
            onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
            onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
            onTapCancel: _enabled
                ? () => setState(() => _pressed = false)
                : null,
            child: AnimatedContainer(
              duration: MoriMotion.hover,
              curve: MoriMotion.hoverCurve,
              width: MoriSpacing.captionButtonWidth,
              height: MoriSpacing.titleBarHeight,
              color: background,
              child: MoriFocusRing(
                visible: _focused,
                borderRadius: BorderRadius.zero,
                child: Center(
                  child: CustomPaint(
                    size: const Size(12, 12),
                    painter: _CaptionGlyphPainter(
                      glyph: widget.glyph,
                      color: foreground,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CaptionGlyphPainter extends CustomPainter {
  const _CaptionGlyphPainter({required this.glyph, required this.color});

  final MoriCaptionGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..strokeJoin = StrokeJoin.miter
      ..strokeCap = StrokeCap.square;

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);

    // Half-extent of the 12×12 glyph box. The pre-v0.8.0 box was 10×10 at 1px
    // stroke with the restore panes offset by only 1.5px: the two strokes
    // merged into a trash-can/clipboard blob, and the close crossing read as a
    // doubled X. A 12px box, a 1.2px stroke and a 4px restore offset keep every
    // glyph one clean shape.
    const double extent = 5.4;

    switch (glyph) {
      case MoriCaptionGlyph.minimize:
        canvas.drawLine(
          const Offset(-extent, 0),
          const Offset(extent, 0),
          paint,
        );
      case MoriCaptionGlyph.maximize:
        canvas.drawRect(
          const Rect.fromLTRB(-extent, -extent, extent, extent),
          paint,
        );
      case MoriCaptionGlyph.restore:
        // Back pane, then front pane, offset diagonally by 4px — enough for
        // two distinct squares instead of one merged blob.
        canvas.drawRect(const Rect.fromLTRB(-1.4, -extent, extent, 1.4), paint);
        canvas.drawRect(const Rect.fromLTRB(-extent, -1.4, 1.4, extent), paint);
      case MoriCaptionGlyph.close:
        canvas.drawLine(
          const Offset(-extent, -extent),
          const Offset(extent, extent),
          paint,
        );
        canvas.drawLine(
          const Offset(extent, -extent),
          const Offset(-extent, extent),
          paint,
        );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CaptionGlyphPainter oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.color != color;
}
