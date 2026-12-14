import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/mori_colors.dart';
import '../../app/theme/mori_shape.dart';
import '../../app/theme/radii.dart';
import '../../app/theme/spacing.dart';
import 'mori_focus_ring.dart';

/// One segment of a [MoriSegmentedControl].
class MoriSegment<T> {
  const MoriSegment({
    required this.value,
    required this.label,
    this.count,
    this.enabled = true,
    this.tooltip,
  });

  final T value;
  final String label;

  /// Optional badge shown after the label (shelf counts in the Library).
  final int? count;

  final bool enabled;

  /// Shown on hover when the segment is disabled, so a greyed segment still
  /// explains itself.
  final String? tooltip;
}

/// A pill-track segmented control (Visual language v2).
///
/// One tab stop for the whole control: Left/Right move the *selection*
/// (skipping disabled segments, wrapping at the ends), Home/End jump to the
/// first/last enabled segment. Semantics are a radio group — each segment is
/// a checkable in a mutually exclusive group. The selected thumb is a raised
/// pill with a subtle shadow; unselected segments are quiet text.
class MoriSegmentedControl<T> extends StatefulWidget {
  const MoriSegmentedControl({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
  });

  final List<MoriSegment<T>> segments;
  final T value;
  final ValueChanged<T> onChanged;
  final String? semanticLabel;

  @override
  State<MoriSegmentedControl<T>> createState() =>
      _MoriSegmentedControlState<T>();
}

class _MoriSegmentedControlState<T> extends State<MoriSegmentedControl<T>> {
  final FocusNode _focusNode = FocusNode();
  bool _focused = false;

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  int get _selectedIndex {
    for (var i = 0; i < widget.segments.length; i++) {
      if (widget.segments[i].value == widget.value) return i;
    }
    return -1;
  }

  void _select(int index) {
    final segment = widget.segments[index];
    if (!segment.enabled || segment.value == widget.value) return;
    widget.onChanged(segment.value);
  }

  void _move(int delta) {
    final segments = widget.segments;
    if (segments.isEmpty) return;
    var index = _selectedIndex;
    for (var step = 0; step < segments.length; step++) {
      index = (index + delta) % segments.length;
      if (index < 0) index += segments.length;
      if (segments[index].enabled) {
        _select(index);
        return;
      }
    }
  }

  void _jump({required bool toEnd}) {
    for (var i = 0; i < widget.segments.length; i++) {
      final index = toEnd ? widget.segments.length - 1 - i : i;
      if (widget.segments[index].enabled) {
        _select(index);
        return;
      }
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final forward = rtl
        ? LogicalKeyboardKey.arrowLeft
        : LogicalKeyboardKey.arrowRight;
    final backward = rtl
        ? LogicalKeyboardKey.arrowRight
        : LogicalKeyboardKey.arrowLeft;
    if (event.logicalKey == forward) {
      _move(1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == backward) {
      _move(-1);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.home) {
      _jump(toEnd: false);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.end) {
      _jump(toEnd: true);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;

    final track = DecoratedBox(
      decoration: MoriShape.decoration(
        color: colors.surfaceSunken,
        radius: MoriRadii.pill,
        side: BorderSide(color: colors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(MoriSpacing.xxs),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (var i = 0; i < widget.segments.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: MoriSpacing.xxs),
              _Segment<T>(
                segment: widget.segments[i],
                selected: widget.segments[i].value == widget.value,
                onTap: () {
                  _focusNode.requestFocus();
                  _select(i);
                },
              ),
            ],
          ],
        ),
      ),
    );

    return Semantics(
      container: true,
      label: widget.semanticLabel,
      child: Focus(
        focusNode: _focusNode,
        onFocusChange: (hasFocus) => setState(() => _focused = hasFocus),
        onKeyEvent: _onKey,
        child: MoriFocusRing(
          visible: _focused,
          borderRadius: MoriRadii.pillAll,
          // 0.8.1: keep the track's visual left edge on the page gutter; the
          // ring extends into the gutter when focused.
          shiftLeft: MoriFocusRing.padding,
          child: track,
        ),
      ),
    );
  }
}

class _Segment<T> extends StatefulWidget {
  const _Segment({
    required this.segment,
    required this.selected,
    required this.onTap,
  });

  final MoriSegment<T> segment;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_Segment<T>> createState() => _SegmentState<T>();
}

class _SegmentState<T> extends State<_Segment<T>> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.mori;
    final segment = widget.segment;
    final selected = widget.selected;
    final enabled = segment.enabled;

    final Color background;
    if (!enabled) {
      background = Colors.transparent;
    } else if (selected) {
      background = colors.surfaceRaised;
    } else if (_pressed) {
      background = colors.surfaceSelected;
    } else if (_hovered) {
      background = colors.surfaceHover;
    } else {
      background = Colors.transparent;
    }

    final foreground = !enabled
        ? colors.onSurfaceSubtle.withValues(alpha: 0.7)
        : selected
        ? colors.onSurface
        : colors.onSurfaceMuted;

    final thumb = Material(
      shape: MoriShape.pill(
        side: BorderSide(
          color: selected ? colors.borderStrong : Colors.transparent,
        ),
      ),
      elevation: selected && enabled ? 2 : 0,
      shadowColor: colors.shadow.withValues(alpha: 0.18),
      color: background,
      clipBehavior: Clip.antiAlias,
      // The segment Semantics node below carries the one label ("Two, 5");
      // the visible label/count text must not merge into it as extra lines.
      child: ExcludeSemantics(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: MoriSpacing.sm),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  segment.label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: foreground,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    letterSpacing: 0,
                  ),
                ),
                if (segment.count != null) ...<Widget>[
                  const SizedBox(width: MoriSpacing.xs),
                  DecoratedBox(
                    decoration: MoriShape.decoration(
                      color: selected
                          ? colors.accentSubtle
                          : colors.surfaceHover,
                      radius: MoriRadii.pill,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: MoriSpacing.xs,
                        vertical: MoriSpacing.xxs,
                      ),
                      child: Text(
                        '${segment.count}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: selected
                              ? colors.accent
                              : colors.onSurfaceMuted,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    Widget result = Semantics(
      // A container per segment: without it every segment merges into the
      // group node's semantics and the radio states disappear.
      container: true,
      checked: selected,
      inMutuallyExclusiveGroup: true,
      selected: selected,
      enabled: enabled,
      label: segment.count == null
          ? segment.label
          : '${segment.label}, ${segment.count}',
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: enabled ? (_) => setState(() => _hovered = true) : null,
        onExit: enabled ? (_) => setState(() => _hovered = false) : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? widget.onTap : null,
          onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
          onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
          child: thumb,
        ),
      ),
    );

    if (!enabled && segment.tooltip != null) {
      result = Tooltip(message: segment.tooltip!, child: result);
    }
    return result;
  }
}
