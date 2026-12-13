import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';

import '../../../core/l10n/mori_strings.dart';
import '../../theme/mori_colors.dart';
import '../../theme/spacing.dart';
import '../shell_providers.dart';
import 'mori_caption_button.dart';

/// The MORI wordmark, now living inside the sidebar (Visual language v2).
///
/// Positive letter-spacing stays here and on section labels only — that is
/// the v2 tracking rule.
class MoriWordmark extends StatelessWidget {
  const MoriWordmark({super.key, this.centered = false});

  final bool centered;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.mori;
    return Text(
      MoriStrings.appName,
      style: theme.textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: 3,
        color: colors.onSurface,
      ),
      textAlign: centered ? TextAlign.center : TextAlign.start,
    );
  }
}

/// The window-control strip overlaid at the top right of the content (v2).
///
/// The native title bar is hidden in `bootstrap()`, so this strip plus the
/// sidebar's wordmark area carry the drag region: the empty stretch drags the
/// window (and double-click maximises, and right-click opens the system menu —
/// all handled by [DragToMoveArea]), while the caption buttons on the right do
/// not. The strip is transparent over Mica and a solid `surface` otherwise.
class MoriTitleBar extends ConsumerWidget {
  const MoriTitleBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).mori;
    final material = ref.watch(windowMaterialProvider);

    return Container(
      height: MoriSpacing.titleBarHeight,
      color: material.isTranslucent ? Colors.transparent : colors.surface,
      child: Row(
        children: <Widget>[
          const Expanded(child: DragToMoveArea(child: SizedBox.expand())),
          const WindowControls(),
        ],
      ),
    );
  }
}

/// Minimize / maximize / close, wired to the native window.
///
/// Kept stateful only to swap the maximize glyph for the restore glyph: Windows sends
/// `WindowMaximizedEvent` and `WindowRestoredEvent` for every path that changes the
/// state, including the ones this widget does not initiate (double-click on the drag
/// area, Win+Up, snapping).
class WindowControls extends StatefulWidget {
  const WindowControls({super.key});

  @override
  State<WindowControls> createState() => _WindowControlsState();
}

class _WindowControlsState extends State<WindowControls> {
  Window? _window;
  ListenerId? _listenerId;
  bool _isMaximized = false;

  @override
  void initState() {
    super.initState();
    _attach();
  }

  void _attach() {
    try {
      final window = WindowManager.instance.getCurrent();
      _window = window;
      if (window == null) {
        return;
      }
      _isMaximized = window.isMaximized;
      _listenerId = window.addListener(_onWindowEvent);
    } catch (_) {
      // No native window: this happens under `flutter test`, where the plugin channel
      // is absent. The buttons render disabled rather than crashing the shell.
      _window = null;
    }
  }

  void _onWindowEvent(WindowEvent event) {
    if (event is! WindowMaximizedEvent && event is! WindowRestoredEvent) {
      return;
    }
    final window = _window;
    if (window == null) {
      return;
    }
    final isMaximized = window.isMaximized;
    if (isMaximized != _isMaximized && mounted) {
      setState(() => _isMaximized = isMaximized);
    }
  }

  @override
  void dispose() {
    final listenerId = _listenerId;
    if (listenerId != null) {
      _window?.removeListener(listenerId);
    }
    super.dispose();
  }

  void _toggleMaximized() {
    final window = _window;
    if (window == null) {
      return;
    }
    if (window.isMaximized) {
      window.unmaximize();
    } else {
      window.maximize();
    }
  }

  void _close() {
    final window = _window;
    if (window == null) {
      return;
    }
    // `close()` returns true once the request is made; a veto arrives asynchronously.
    // False means the request could not be made at all, so the app would be stuck with
    // an unclosable window — quit outright instead.
    if (!window.close()) {
      exit(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final window = _window;
    final glyph = captionGlyphForMaximized(_isMaximized);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        MoriCaptionButton(
          glyph: MoriCaptionGlyph.minimize,
          tooltip: MoriStrings.minimizeWindow,
          onPressed: window?.minimize,
        ),
        // MaximizeButtonArea registers these bounds with the shell so Windows 11 opens
        // its snap layouts on hover — a hidden title bar otherwise takes that away.
        if (window == null)
          MoriCaptionButton(
            glyph: glyph,
            tooltip: _isMaximized
                ? MoriStrings.restoreWindow
                : MoriStrings.maximizeWindow,
          )
        else
          MaximizeButtonArea(
            window: window,
            child: MoriCaptionButton(
              glyph: glyph,
              tooltip: _isMaximized
                  ? MoriStrings.restoreWindow
                  : MoriStrings.maximizeWindow,
              onPressed: _toggleMaximized,
            ),
          ),
        MoriCaptionButton(
          glyph: MoriCaptionGlyph.close,
          tooltip: MoriStrings.closeWindow,
          onPressed: window == null ? null : _close,
          destructive: true,
        ),
      ],
    );
  }
}
