import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme/elevation.dart';
import '../../app/theme/mori_colors.dart';
import '../../app/theme/motion.dart';
import '../../app/theme/radii.dart';
import '../../app/theme/spacing.dart';
import '../../core/l10n/mori_strings.dart';
import 'mori_surface.dart';

/// Shows a v2 sheet: a panel centred near the top of the window, 400–460 wide,
/// radius 16, over a scrim.
///
/// Contract (all covered by tests):
/// - Esc closes when [barrierDismissible]; a non-dismissible sheet ignores
///   both Esc and scrim taps.
/// - Focus is trapped inside while open, [initialFocus] is honoured when
///   given, and focus returns to whatever held it before the sheet opened.
/// - The result passed to `Navigator.pop` is returned to the caller.
/// - Enter is a fade + 8px slide in at most 200ms, and there is *no*
///   animation when the user requested reduced motion.
Future<T?> showMoriSheet<T>(
  BuildContext context,
  WidgetBuilder builder, {
  bool barrierDismissible = true,
  FocusNode? initialFocus,
}) async {
  final previousFocus = FocusManager.instance.primaryFocus;
  final reducedMotion = MediaQuery.of(context).disableAnimations;

  final result = await showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MoriStrings.dismiss,
    barrierColor: Colors.transparent,
    transitionDuration: reducedMotion ? Duration.zero : MoriMotion.sheetIn,
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      if (reducedMotion) {
        return child;
      }
      final t = MoriMotion.enter.transform(animation.value);
      return Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - t)),
          child: child,
        ),
      );
    },
    pageBuilder: (dialogContext, animation, secondaryAnimation) =>
        _MoriSheetHost(
          barrierDismissible: barrierDismissible,
          initialFocus: initialFocus,
          builder: builder,
        ),
  );

  void restoreFocus() {
    if (previousFocus != null && previousFocus.canRequestFocus) {
      previousFocus.requestFocus();
    }
  }

  restoreFocus();
  // The dialog route's own focus scope can still be disposing its focused
  // child in the same microtask the result arrives in; restoring again on
  // the next frame wins that race instead of stranding focus on nothing.
  WidgetsBinding.instance.addPostFrameCallback((_) => restoreFocus());
  return result;
}

class _MoriSheetHost extends StatefulWidget {
  const _MoriSheetHost({
    required this.barrierDismissible,
    required this.initialFocus,
    required this.builder,
  });

  final bool barrierDismissible;
  final FocusNode? initialFocus;
  final WidgetBuilder builder;

  @override
  State<_MoriSheetHost> createState() => _MoriSheetHostState();
}

class _MoriSheetHostState extends State<_MoriSheetHost> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final node = widget.initialFocus;
      if (node != null && node.canRequestFocus) {
        node.requestFocus();
      }
    });
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      if (widget.barrierDismissible) {
        Navigator.of(context).pop();
      }
      // Handled either way: a non-dismissible sheet swallows Esc instead of
      // letting it fall through to whatever sits underneath.
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;
    final scrim = colors.onSurface.withValues(alpha: 0.32);

    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: Semantics(
            button: widget.barrierDismissible,
            label: widget.barrierDismissible ? MoriStrings.dismiss : null,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.barrierDismissible
                  ? () => Navigator.of(context).pop()
                  : null,
              child: ColoredBox(color: scrim),
            ),
          ),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(
              top: MoriSpacing.huge + MoriSpacing.xl,
              left: MoriSpacing.xl,
              right: MoriSpacing.xl,
              bottom: MoriSpacing.xl,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 400, maxWidth: 460),
              child: FocusScope(
                child: FocusTraversalGroup(
                  policy: WidgetOrderTraversalPolicy(),
                  child: Focus(
                    onKeyEvent: _onKey,
                    child: MoriSurface(
                      radius: MoriRadii.sheet,
                      elevation: MoriElevationLevel.sheet,
                      padding: MoriSpacing.dialogPadding,
                      child: Builder(builder: widget.builder),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
