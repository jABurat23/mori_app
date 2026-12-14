import 'package:flutter/foundation.dart' show kDebugMode;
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

/// How caption glyphs are drawn (0.8.1 debug switch `MORI_DEBUG_CAPTION`).
///
/// The tester reported a bin-shaped restore glyph and a doubled close X in
/// 0.8.0 screenshots. Code reading does not prove a native caption overlay is
/// drawn under our painted glyphs (see the 0.8.1 report), so the switch lets
/// a human distinguish the causes on the real window:
/// - [painted] (default): the custom-painted glyphs, as shipped;
/// - [none]: the buttons stay clickable but paint *no* glyph — anything still
///   visible in the strip must be drawn natively underneath;
/// - [segoe]: the glyphs from the Windows icon font, for comparison.
enum MoriCaptionGlyphStyle { painted, none, segoe }

/// Parses a `MORI_DEBUG_CAPTION` value; unknown values mean [painted].
MoriCaptionGlyphStyle parseMoriCaptionGlyphStyle(String raw) =>
    switch (raw.trim().toLowerCase()) {
      'none' => MoriCaptionGlyphStyle.none,
      'segoe' => MoriCaptionGlyphStyle.segoe,
      _ => MoriCaptionGlyphStyle.painted,
    };

/// The active caption glyph style.
///
/// Debug-only: release builds always paint, whatever the define says.
MoriCaptionGlyphStyle get moriCaptionGlyphStyle {
  if (!kDebugMode) {
    return MoriCaptionGlyphStyle.painted;
  }
  return parseMoriCaptionGlyphStyle(
    const String.fromEnvironment('MORI_DEBUG_CAPTION', defaultValue: 'painted'),
  );
}

/// The Segoe Fluent Icons codepoint string for [glyph] (0.8.1 `segoe` style):
/// minimise U+E921, maximise U+E922, restore U+E923, close U+E8BB.
String segoeCaptionGlyph(MoriCaptionGlyph glyph) =>
    String.fromCharCode(switch (glyph) {
      MoriCaptionGlyph.minimize => 0xE921,
      MoriCaptionGlyph.maximize => 0xE922,
      MoriCaptionGlyph.restore => 0xE923,
      MoriCaptionGlyph.close => 0xE8BB,
    });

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
    this.glyphStyle,
  });

  final MoriCaptionGlyph glyph;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool destructive;

  /// Overrides the debug glyph style for this button (tests). Defaults to
  /// [moriCaptionGlyphStyle] at build time.
  final MoriCaptionGlyphStyle? glyphStyle;

  @override
  State<MoriCaptionButton> createState() => _MoriCaptionButtonState();
}

class _MoriCaptionButtonState extends State<MoriCaptionButton> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  bool get _enabled => widget.onPressed != null;

  Widget _glyph(Color foreground) {
    final style = widget.glyphStyle ?? moriCaptionGlyphStyle;
    return switch (style) {
      MoriCaptionGlyphStyle.painted => CustomPaint(
        size: const Size(12, 12),
        painter: _CaptionGlyphPainter(glyph: widget.glyph, color: foreground),
      ),
      // Same box, no paint: the button stays clickable and focusable, so
      // anything visible in the strip under this style is not ours.
      MoriCaptionGlyphStyle.none => const SizedBox(width: 12, height: 12),
      MoriCaptionGlyphStyle.segoe => Text(
        segoeCaptionGlyph(widget.glyph),
        style: TextStyle(
          fontFamily: 'Segoe Fluent Icons',
          fontFamilyFallback: const ['Segoe MDL2 Assets'],
          fontSize: 12,
          height: 1,
          color: foreground,
        ),
      ),
    };
  }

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
                child: Center(child: _glyph(foreground)),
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
