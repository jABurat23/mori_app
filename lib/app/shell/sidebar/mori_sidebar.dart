import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';

import '../../../core/l10n/mori_strings.dart';
import '../../../shared/icons/mori_icons.dart';
import '../../../shared/widgets/mori_focus_ring.dart';
import '../../theme/mori_colors.dart';
import '../../theme/mori_shape.dart';
import '../../theme/motion.dart';
import '../../theme/radii.dart';
import '../../theme/spacing.dart';
import '../mori_destination.dart';
import '../shell_providers.dart';
import '../title_bar/mori_title_bar.dart';

/// The collapsible navigation rail.
///
/// Width is the only animated property — 240px to 68px over `MoriMotion.sidebar`, as
/// specified in `docs/DESIGN.md` §6. The labels fade with it and are clipped by the
/// shrinking panel, so nothing reflows mid-animation.
class MoriSidebar extends ConsumerWidget {
  const MoriSidebar({
    super.key,
    required this.expanded,
    required this.canToggle,
    required this.selectedIndex,
    required this.onSelect,
    required this.onToggle,
  });

  /// The *rendered* state, after the width-based force-collapse has been applied.
  final bool expanded;

  /// False when the window is too narrow to expand into. The toggle stays visible but
  /// disabled, so the control does not appear broken.
  final bool canToggle;

  /// Index into [MoriDestination.values], matching the router's branch order.
  final int selectedIndex;

  final ValueChanged<int> onSelect;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).mori;
    final material = ref.watch(windowMaterialProvider);

    return AnimatedContainer(
      duration: MoriMotion.sidebar,
      curve: MoriMotion.standard,
      width: expanded
          ? MoriSpacing.sidebarExpanded
          : MoriSpacing.sidebarCollapsed,
      decoration: BoxDecoration(
        color: material.isTranslucent
            ? colors.surface.withValues(alpha: 0.72)
            : colors.surface,
        border: Border(right: BorderSide(color: colors.border)),
      ),
      child: Column(
        children: <Widget>[
          // The wordmark lives inside the sidebar now (v2 unification): the
          // sidebar runs from the very top of the window, and this strip is
          // part of the drag region, so the window still drags from here.
          SizedBox(
            height: MoriSpacing.titleBarHeight,
            child: DragToMoveArea(
              child: Padding(
                padding: EdgeInsets.only(left: expanded ? MoriSpacing.lg : 0),
                child: Align(
                  alignment: expanded ? Alignment.centerLeft : Alignment.center,
                  child: expanded
                      ? const MoriWordmark()
                      : const SizedBox.shrink(),
                ),
              ),
            ),
          ),
          for (final (index, destination) in MoriDestination.primary.indexed)
            _SidebarRow(
              icon: destination.icon,
              selectedIcon: destination.selectedIcon,
              label: destination.label,
              shortcut: destination.shortcut,
              expanded: expanded,
              selected: index == selectedIndex,
              onTap: () => onSelect(index),
            ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: MoriSpacing.sm),
            child: Divider(color: colors.border, height: 1),
          ),
          const SizedBox(height: MoriSpacing.xs),
          _SidebarRow(
            icon: MoriDestination.secondary.icon,
            selectedIcon: MoriDestination.secondary.selectedIcon,
            label: MoriDestination.secondary.label,
            shortcut: MoriDestination.secondary.shortcut,
            expanded: expanded,
            selected:
                selectedIndex ==
                MoriDestination.values.indexOf(MoriDestination.secondary),
            onTap: () => onSelect(
              MoriDestination.values.indexOf(MoriDestination.secondary),
            ),
          ),
          _SidebarRow(
            icon: expanded
                ? MoriIcons.caretDoubleLeft
                : MoriIcons.caretDoubleRight,
            label: expanded
                ? MoriStrings.collapseSidebar
                : MoriStrings.expandSidebar,
            expanded: expanded,
            enabled: canToggle,
            onTap: onToggle,
          ),
          const SizedBox(height: MoriSpacing.xs),
        ],
      ),
    );
  }
}

/// One row in the sidebar: nav destination or the collapse toggle.
///
/// The pill is 32px tall inside a 40px row; the extra 8 is [MoriFocusRing]'s reserved
/// band, so the ring never overlaps the neighbouring row and never shifts layout.
class _SidebarRow extends StatefulWidget {
  const _SidebarRow({
    required this.icon,
    required this.label,
    required this.expanded,
    required this.onTap,
    this.selectedIcon,
    this.shortcut,
    this.selected = false,
    this.enabled = true,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String label;
  final String? shortcut;
  final bool expanded;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  State<_SidebarRow> createState() => _SidebarRowState();
}

class _SidebarRowState extends State<_SidebarRow> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.mori;

    final Color background;
    if (!widget.enabled) {
      background = Colors.transparent;
    } else if (widget.selected) {
      background = colors.surfaceSelected;
    } else if (_pressed) {
      background = colors.surfaceSelected;
    } else if (_hovered) {
      background = colors.surfaceHover;
    } else {
      background = Colors.transparent;
    }

    final Color foreground;
    if (!widget.enabled) {
      foreground = colors.onSurfaceSubtle.withValues(alpha: 0.5);
    } else if (widget.selected) {
      foreground = colors.onSurface;
    } else {
      foreground = colors.onSurfaceMuted;
    }

    final Color iconColor = !widget.enabled
        ? foreground
        : widget.selected
        ? colors.accent
        : foreground;

    final icon = Icon(
      widget.selected && widget.selectedIcon != null
          ? widget.selectedIcon!
          : widget.icon,
      size: 18,
      color: iconColor,
    );

    final Widget pill = AnimatedContainer(
      duration: MoriMotion.hover,
      curve: MoriMotion.hoverCurve,
      height: 32,
      decoration: MoriShape.decoration(
        color: background,
        radius: MoriRadii.pill,
      ),
      // The label is laid out at its natural width and clipped by the shrinking pill,
      // rather than reflowing inside it. A `Row` that tries to fit a fixed-width icon
      // into a 36px rail mid-animation overflows by 15px; clipping is also what a macOS
      // rail actually does, and it keeps the icon at a constant left inset instead of
      // sliding toward the centre.
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.centerLeft,
          maxWidth: double.infinity,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                icon,
                const SizedBox(width: MoriSpacing.sm),
                ExcludeSemantics(
                  excluding: !widget.expanded,
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    softWrap: false,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: foreground,
                      fontWeight: widget.selected
                          ? FontWeight.w500
                          : FontWeight.w400,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    Widget row = FocusableActionDetector(
      enabled: widget.enabled,
      mouseCursor: widget.enabled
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
            if (widget.enabled) {
              widget.onTap();
            }
            return null;
          },
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.enabled ? widget.onTap : null,
        onTapDown: widget.enabled
            ? (_) => setState(() => _pressed = true)
            : null,
        onTapUp: widget.enabled
            ? (_) => setState(() => _pressed = false)
            : null,
        onTapCancel: widget.enabled
            ? () => setState(() => _pressed = false)
            : null,
        child: MoriFocusRing(
          visible: _focused,
          borderRadius: MoriRadii.pillAll,
          child: pill,
        ),
      ),
    );

    // A collapsed rail shows icons only, so the label and its accelerator have to be
    // recoverable on hover — `docs/DESIGN.md` §8 makes this mandatory.
    if (!widget.expanded) {
      row = Tooltip(
        message: widget.shortcut == null
            ? widget.label
            : '${widget.label}  ·  ${widget.shortcut}',
        waitDuration: const Duration(milliseconds: 400),
        child: row,
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: MoriSpacing.sm),
      child: row,
    );
  }
}
