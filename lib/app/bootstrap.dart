import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';

import '../core/l10n/mori_strings.dart';
import '../core/logging/app_logger.dart';
import '../core/utilities/single_instance.dart';
import 'mori_app.dart';
import 'shell/window_material.dart';
import 'theme/spacing.dart';

/// Everything that must happen before the first frame.
///
/// Order matters: logging first (so failures below are recorded), then the single
/// instance lock (so a second window never opens the database), then the window.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  await AppLogger.init();
  AppLogger.log.info('MORI starting');

  if (!await SingleInstance.claim()) {
    AppLogger.log.warning(
      'Another MORI instance is already running; exiting this one.',
    );
    exit(0);
  }

  _configureWindow();

  // Resolved before the first frame so the window never flashes the wrong material.
  // `ThemeMode.system` is the only preference that exists until the settings table
  // lands, so the platform brightness is the correct initial guess.
  await MoriWindowMaterial.initialize(
    isDark: PlatformDispatcher.instance.platformBrightness == Brightness.dark,
  );

  // The runner shows the window from its first-frame callback, so nothing here calls
  // `show()`: doing so would present an empty window before Flutter has painted.
  runApp(const ProviderScope(child: MoriApp()));
}

/// Applies the window geometry and chrome from `docs/DESIGN.md` §3.4.
///
/// The native title bar is hidden here because [MoriTitleBar] replaces it. That is only
/// safe because the custom bar draws minimize, maximize and close itself — a hidden bar
/// with no caption buttons would leave the window unclosable.
void _configureWindow() {
  final Window? window;
  try {
    window = WindowManager.instance.getCurrent();
  } catch (error, stackTrace) {
    AppLogger.log.warning(
      'No native window at bootstrap; using runner defaults.',
      error,
      stackTrace,
    );
    return;
  }

  if (window == null) {
    AppLogger.log.warning(
      'No native window at bootstrap; using runner defaults.',
    );
    return;
  }

  window
    ..title = MoriStrings.appName
    ..titleBarStyle = TitleBarStyle.hidden
    ..minimumSize = MoriSpacing.minimumWindowSize.toNative()
    ..center();

  window.setCornerPreference(WindowCornerPreference.round);
  window.setSize(MoriSpacing.designWindowSize.toNative(), false);
}
