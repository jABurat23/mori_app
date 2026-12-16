import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/mori_colors.dart';
import '../../app/theme/mori_shape.dart';
import '../../app/theme/motion.dart';
import '../../app/theme/radii.dart';
import '../../app/theme/spacing.dart';
import 'mori_focus_ring.dart';

/// Visual weight of a [MoriButton] (Visual language v2).
enum MoriButtonTone {
  /// Filled with the accent (moss) colour. One primary action per surface.
  primary,

  /// Raised surface with a border. The default.
  secondary,

  /// Borderless; fills only on hover/press. For quiet tertiary actions.
  ghost,

  /// Filled danger. For the confirming half of a destructive pair.
  destructive,

  /// Outline danger. Kept for existing call sites; prefer [destructive] for
  /// the filled treatment in sheets.
  danger,
}

/// Height of a [MoriButton]: the v2 control sizes, 32 and 40.
enum MoriButtonSize {
  small(32),
  regular(40);

  const MoriButtonSize(this.height);

  final double height;
}

/// MORI's button (`docs/DESIGN.md` §3.2, §8; Visual language v2).
///
/// Every state in §8 is represented: default, hover, active, focus-visible,
/// selected, disabled, loading and error. Pointer hover only changes the fill;
/// the focus ring is keyboard-only, as §8 requires.
///
/// The button owns its [FocusNode] through [FocusableActionDetector] unless the
/// caller supplies one, so Enter and Space activate it and Tab reaches it in
/// visual order.
class MoriButton extends StatefulWidget {
  const MoriButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.tone = MoriButtonTone.secondary,
    this.size = MoriButtonSize.regular,
    this.focusNode,
    this.isSelected = false,
    this.isLoading = false,
    this.isError = false,
    this.autofocus = false,
  });

  final String label;

  /// `null` disables the button.
  final VoidCallback? onPressed;

  final IconData? icon;
  final MoriButtonTone tone;
  final MoriButtonSize size;
  final FocusNode? focusNode;
  final bool isSelected;
  final bool isLoading;
  final bool isError;
  final bool autofocus;

  @override
  State<MoriButton> createState() => _MoriButtonState();
}

class _MoriButtonState extends State<MoriButton> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focusVisible = false;

  bool get _enabled => widget.onPressed != null && !widget.isLoading;

  void _activate() {
    if (!_enabled) {
      return;
    }
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.mori;
    final palette = _palette(colors);
    final small = widget.size == MoriButtonSize.small;
    final radius = small ? MoriRadii.control : MoriRadii.md;

    final content = AnimatedContainer(
      duration: MoriMotion.control,
      curve: MoriMotion.standard,
      constraints: BoxConstraints(minHeight: widget.size.height, minWidth: 64),
      padding: EdgeInsets.symmetric(
        horizontal: small ? MoriSpacing.sm : MoriSpacing.md,
      ),
      // No `alignment: Alignment.center` here: an `Align` child expands to the
      // largest width its parent offers, which stretched every button placed in
      // a loose-width slot (the empty states) to the slot's full width. The
      // container now shrinks to its Row, and the Row centres its content, so
      // a caller that *does* impose a minimum width (the empty-state slot's
      // 120px) gets a centred label instead of a left-aligned one.
      decoration: MoriShape.decoration(
        color: palette.background,
        radius: radius,
        side: palette.borderSide,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          if (widget.isLoading)
            SizedBox(
              width: small ? 14 : 16,
              height: small ? 14 : 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: palette.foreground,
              ),
            )
          else if (widget.icon != null)
            Icon(widget.icon, size: small ? 16 : 18, color: palette.foreground),
          if (widget.isLoading || widget.icon != null)
            const SizedBox(width: MoriSpacing.xs),
          Flexible(
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  (small
                          ? theme.textTheme.bodySmall
                          : theme.textTheme.bodyMedium)
                      ?.copyWith(
                        color: palette.foreground,
                        fontWeight: FontWeight.w500,
                      ),
            ),
          ),
        ],
      ),
    );

    return MoriFocusRing(
      visible: _focusVisible,
      borderRadius: BorderRadius.all(Radius.circular(radius)),
      child: Semantics(
        button: true,
        enabled: _enabled,
        label: widget.label,
        child: FocusableActionDetector(
          focusNode: widget.focusNode,
          enabled: _enabled,
          autofocus: widget.autofocus,
          onShowFocusHighlight: (value) =>
              setState(() => _focusVisible = value),
          mouseCursor: _enabled
              ? SystemMouseCursors.click
              : SystemMouseCursors.basic,
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          },
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                _activate();
                return null;
              },
            ),
          },
          child: MouseRegion(
            cursor: _enabled
                ? SystemMouseCursors.click
                : SystemMouseCursors.basic,
            onEnter: _enabled ? (_) => setState(() => _hovered = true) : null,
            onExit: _enabled ? (_) => setState(() => _hovered = false) : null,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: _enabled
                  ? (_) => setState(() => _pressed = true)
                  : null,
              onTapUp: _enabled
                  ? (_) => setState(() => _pressed = false)
                  : null,
              onTapCancel: _enabled
                  ? () => setState(() => _pressed = false)
                  : null,
              onTap: _enabled ? _activate : null,
              child: content,
            ),
          ),
        ),
      ),
    );
  }

  _ButtonPalette _palette(MoriColors colors) {
    if (!_enabled) {
      return _ButtonPalette(
        background: colors.surfaceSunken,
        foreground: colors.onSurfaceSubtle,
        borderSide: BorderSide(color: colors.border),
      );
    }

    if (widget.isError) {
      return _ButtonPalette(
        background: _hovered ? colors.surfaceHover : colors.surfaceRaised,
        foreground: colors.danger,
        borderSide: BorderSide(color: colors.danger),
      );
    }

    switch (widget.tone) {
      case MoriButtonTone.primary:
        final overlay = _pressed ? 0.16 : (_hovered ? 0.08 : 0.0);
        return _ButtonPalette(
          background: overlay == 0
              ? colors.accent
              : Color.alphaBlend(
                  colors.onAccent.withValues(alpha: overlay),
                  colors.accent,
                ),
          foreground: colors.onAccent,
          borderSide: BorderSide(color: colors.accent),
        );
      case MoriButtonTone.destructive:
        final overlay = _pressed ? 0.16 : (_hovered ? 0.08 : 0.0);
        return _ButtonPalette(
          background: overlay == 0
              ? colors.danger
              : Color.alphaBlend(
                  colors.onDanger.withValues(alpha: overlay),
                  colors.danger,
                ),
          foreground: colors.onDanger,
          borderSide: BorderSide(color: colors.danger),
        );
      case MoriButtonTone.danger:
        return _ButtonPalette(
          background: _pressed
              ? colors.surfaceSelected
              : (_hovered ? colors.surfaceHover : colors.surfaceRaised),
          foreground: colors.danger,
          borderSide: BorderSide(
            color: _hovered || _pressed ? colors.danger : colors.borderStrong,
          ),
        );
      case MoriButtonTone.ghost:
        return _ButtonPalette(
          background: _pressed || widget.isSelected
              ? colors.surfaceSelected
              : (_hovered ? colors.surfaceHover : Colors.transparent),
          foreground: _hovered || _pressed || widget.isSelected
              ? colors.onSurface
              : colors.onSurfaceMuted,
          borderSide: BorderSide.none,
        );
      case MoriButtonTone.secondary:
        return _ButtonPalette(
          background: _pressed || widget.isSelected
              ? colors.surfaceSelected
              : (_hovered ? colors.surfaceHover : colors.surfaceRaised),
          foreground: colors.onSurface,
          borderSide: BorderSide(
            color: _hovered || _pressed || widget.isSelected
                ? colors.borderStrong
                : colors.border,
          ),
        );
    }
  }
}

class _ButtonPalette {
  const _ButtonPalette({
    required this.background,
    required this.foreground,
    required this.borderSide,
  });

  final Color background;
  final Color foreground;
  final BorderSide borderSide;
}
