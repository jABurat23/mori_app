import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';

import '../core/logging/app_logger.dart';
import '../core/utilities/single_instance.dart';
import 'mori_app.dart';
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

  runApp(const ProviderScope(child: MoriApp()));
}

/// Applies the window geometry from `docs/DESIGN.md` §3.4.
///
/// Title bar stays native until the custom shell exists — a hidden bar with no caption
/// buttons would leave the window unclosable.
void _configureWindow() {
  final window = WindowManager.instance.getCurrent();
  if (window == null) {
    // The Windows runner still creates and shows its default window, so this is not
    // fatal; it only means the geometry tokens were not applied.
    AppLogger.log.warning(
      'No native window at bootstrap; using runner defaults.',
    );
    return;
  }

  window
    ..title = 'MORI'
    ..minimumSize = MoriSpacing.minimumWindowSize.toNative()
    ..center();

  window.setSize(MoriSpacing.designWindowSize.toNative(), false);
  window.show();
}
