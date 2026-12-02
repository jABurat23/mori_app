import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/l10n/mori_strings.dart';
import 'router/app_router.dart';
import 'shell/window_material.dart';
import 'theme/app_theme.dart';
import 'theme/theme_mode.dart';

/// Root widget. Owns theme selection, the router, and the window material; nothing else
/// lives here.
class MoriApp extends ConsumerWidget {
  const MoriApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: MoriStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: MoriTheme.light(),
      darkTheme: MoriTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
      // Sits below the theme, above the navigator, so the resolved brightness is
      // available before the first frame is painted.
      builder: (context, child) =>
          _WindowMaterialSync(child: child ?? const SizedBox.shrink()),
    );
  }
}

/// Keeps the native window material in step with the resolved theme.
///
/// Mica has a light and a dark variant, and DWM has to be told which one to use. Doing
/// it here rather than in `bootstrap()` means following the system when the user changes
/// their Windows theme mid-session, which is what `ThemeMode.system` promises.
class _WindowMaterialSync extends StatefulWidget {
  const _WindowMaterialSync({required this.child});

  final Widget child;

  @override
  State<_WindowMaterialSync> createState() => _WindowMaterialSyncState();
}

class _WindowMaterialSyncState extends State<_WindowMaterialSync> {
  Brightness? _applied;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();

    final brightness = Theme.of(context).brightness;
    if (brightness == _applied) {
      return;
    }
    _applied = brightness;

    // Fire and forget: a refused effect degrades to solid chrome and is logged. It must
    // never block or fail a frame.
    unawaited(MoriWindowMaterial.sync(isDark: brightness == Brightness.dark));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
