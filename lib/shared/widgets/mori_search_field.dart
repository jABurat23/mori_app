import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/mori_colors.dart';
import '../../app/theme/mori_shape.dart';
import '../../app/theme/radii.dart';
import '../../app/theme/spacing.dart';
import '../../core/l10n/mori_strings.dart';
import '../../shared/icons/mori_icons.dart';
import 'mori_focus_ring.dart';

/// The v2 search field: 32 high, filled tint with no border, a leading
/// magnifier, a clear button while non-empty, Esc clears, and the standard
/// focus ring. `Ctrl+F` handling stays with the owning screen (it focuses
/// [focusNode]).
class MoriSearchField extends StatefulWidget {
  const MoriSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onClear,
    this.focusNode,
    this.hintText = MoriStrings.searchLibrary,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final String hintText;
  final bool autofocus;

  @override
  State<MoriSearchField> createState() => _MoriSearchFieldState();
}

class _MoriSearchFieldState extends State<MoriSearchField> {
  late final FocusNode _ownFocusNode = FocusNode(debugLabel: 'mori-search');
  bool _focused = false;

  FocusNode get _focusNode => widget.focusNode ?? _ownFocusNode;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(MoriSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
    }
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownFocusNode).removeListener(_onFocusChanged);
      _focusNode.addListener(_onFocusChanged);
      _focused = _focusNode.hasFocus;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _focusNode.removeListener(_onFocusChanged);
    _ownFocusNode.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (mounted) setState(() {});
  }

  void _onFocusChanged() {
    if (!mounted) return;
    final focused = _focusNode.hasFocus;
    if (focused != _focused) {
      setState(() => _focused = focused);
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        widget.controller.text.isNotEmpty) {
      widget.onClear();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;
    final hasText = widget.controller.text.isNotEmpty;

    final field = DecoratedBox(
      decoration: MoriShape.decoration(
        color: colors.surfaceSunken,
        radius: MoriRadii.control,
      ),
      child: SizedBox(
        height: 32,
        child: Row(
          children: <Widget>[
            const SizedBox(width: MoriSpacing.sm),
            Icon(
              MoriIcons.magnifyingGlass,
              size: 16,
              color: colors.onSurfaceMuted,
            ),
            const SizedBox(width: MoriSpacing.xs),
            Expanded(
              child: TextField(
                controller: widget.controller,
                focusNode: _focusNode,
                autofocus: widget.autofocus,
                onChanged: widget.onChanged,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colors.onSurface),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  hintText: widget.hintText,
                  hintStyle: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colors.onSurfaceSubtle),
                ),
              ),
            ),
            if (hasText)
              IconButton(
                icon: Icon(MoriIcons.x, size: 14, color: colors.onSurfaceMuted),
                tooltip: MoriStrings.searchClearTooltip,
                onPressed: () {
                  widget.onClear();
                  _focusNode.requestFocus();
                },
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
              )
            else
              const SizedBox(width: MoriSpacing.sm),
          ],
        ),
      ),
    );

    // The ancestor Focus is deliberately non-focusable: it only borrows the
    // key events bubbling up from the text field (Esc clears). Wrapping the
    // TextField in a Focus that owns the *same* node makes the node its own
    // parent, which the focus manager rejects. The ring is driven by a
    // listener on the field's node instead.
    return Focus(
      canRequestFocus: false,
      onKeyEvent: _onKey,
      child: MoriFocusRing(
        visible: _focused,
        borderRadius: MoriRadii.controlAll,
        child: field,
      ),
    );
  }
}
