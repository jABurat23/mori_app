import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/mori_colors.dart';
import '../../app/theme/motion.dart';
import '../../app/theme/radii.dart';
import '../../app/theme/spacing.dart';
import 'mori_focus_ring.dart';

/// Visual weight of a [MoriButton].
enum MoriButtonTone {
  /// Filled with the accent colour. One primary action per surface.
  primary,

  /// Raised surface with a border. The default.
  secondary,

  /// For destructive actions; the label and border use the danger role.
  danger,
}

/// MORI's button (`docs/DESIGN.md` §3.2, §8).
///
/// Every state in §8 is represented: default, hover, active, focus-visible,
/// selected, disabled, loading and error. Pointer hover only changes the fill;
/// the focus ring is keyboard-only, as §8 requires.
///
/// The button owns its [FocusNode] through [FocusableActionDetector], so Enter
/// and Space activate it and Tab reaches it in visual order.
class MoriButton extends StatefulWidget {
  const MoriButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.tone = MoriButtonTone.secondary,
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

    final content = AnimatedContainer(
      duration: MoriMotion.control,
      curve: MoriMotion.standard,
      constraints: const BoxConstraints(minHeight: 40, minWidth: 64),
      padding: const EdgeInsets.symmetric(
        horizontal: MoriSpacing.md,
        vertical: MoriSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: MoriRadii.mdAll,
        border: Border.all(color: palette.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (widget.isLoading)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: palette.foreground,
              ),
            )
          else if (widget.icon != null)
            Icon(widget.icon, size: 18, color: palette.foreground),
          if (widget.isLoading || widget.icon != null)
            const SizedBox(width: MoriSpacing.xs),
          Text(
            widget.label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: palette.foreground,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );

    return MoriFocusRing(
      visible: _focusVisible,
      borderRadius: MoriRadii.mdAll,
      child: Semantics(
        button: true,
        enabled: _enabled,
        label: widget.label,
        child: FocusableActionDetector(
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
        border: colors.border,
      );
    }

    if (widget.isError) {
      return _ButtonPalette(
        background: _hovered ? colors.surfaceHover : colors.surfaceRaised,
        foreground: colors.danger,
        border: colors.danger,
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
          border: colors.accent,
        );
      case MoriButtonTone.danger:
        return _ButtonPalette(
          background: _pressed
              ? colors.surfaceSelected
              : (_hovered ? colors.surfaceHover : colors.surfaceRaised),
          foreground: colors.danger,
          border: _hovered || _pressed ? colors.danger : colors.borderStrong,
        );
      case MoriButtonTone.secondary:
        return _ButtonPalette(
          background: _pressed || widget.isSelected
              ? colors.surfaceSelected
              : (_hovered ? colors.surfaceHover : colors.surfaceRaised),
          foreground: colors.onSurface,
          border: _hovered || _pressed || widget.isSelected
              ? colors.borderStrong
              : colors.border,
        );
    }
  }
}

class _ButtonPalette {
  const _ButtonPalette({
    required this.background,
    required this.foreground,
    required this.border,
  });

  final Color background;
  final Color foreground;
  final Color border;
}
