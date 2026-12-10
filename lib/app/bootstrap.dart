import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';

import '../core/database/app_database.dart';
import '../core/database/connection.dart';
import '../core/database/pre_migration_backup.dart';
import '../core/l10n/mori_strings.dart';
import '../core/logging/app_logger.dart';
import '../core/utilities/clock.dart';
import '../core/utilities/single_instance.dart';
import '../data/repositories/drift_fetch_cache_repository.dart';
import '../data/repositories/drift_source_repository.dart';
import '../domain/repositories/fetch_cache_repository.dart';
import 'mori_app.dart';
import 'providers/data_providers.dart';
import 'shell/window_material.dart';
import 'startup_failure_app.dart';
import 'startup_result.dart';
import 'theme/spacing.dart';

/// Everything that must happen before the first frame.
///
/// Order matters: logging first (so failures below are recorded), then the single
/// instance lock (so a second window never opens the database), then the window,
/// then the database.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Paths come first because the log directory is one of them; the logger is the
  // first thing that can report a failure in everything after it.
  final paths = await DataPaths.resolve();
  await AppLogger.init(logDirectory: paths.logs);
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

  final startup = await prepareStartup(paths: paths);

  // The runner shows the window from its first-frame callback, so nothing here calls
  // `show()`: doing so would present an empty window before Flutter has painted.
  switch (startup) {
    case StartupReady(:final database):
      runApp(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(database),
            dataPathsProvider.overrideWithValue(paths),
          ],
          child: const MoriApp(),
        ),
      );
    case StartupFailed(:final failure):
      runApp(StartupFailureApp(failure: failure));
  }
}

/// Opens and verifies the database, then performs the housekeeping that must not
/// stop the app.
///
/// [paths] is resolved by the caller so tests can point it at a temporary
/// directory. [clock] is a test seam for the sweep's orphan grace. [runSweep] is
/// a test seam that lets a test prove a sweep failure cannot fail startup.
Future<StartupResult> prepareStartup({
  required DataPaths paths,
  Clock? clock,
  @visibleForTesting
  Future<void> Function(FetchCacheRepository cache)? runSweep,
}) async {
  final effectiveClock = clock ?? const SystemClock();
  AppDatabase? database;

  try {
    database = await AppDatabase.open(dataDirectory: paths.root);
    final sources = DriftSourceRepository(database, clock: effectiveClock);
    await sources.ensureBuiltinSources();
  } on DatabaseTooNewException catch (error, stackTrace) {
    await database?.close();
    AppLogger.log.severe(
      'Refusing a database written by a newer MORI',
      error,
      stackTrace,
    );
    return StartupResult.failed(
      StartupFailure(
        kind: StartupFailureKind.databaseTooNew,
        message: MoriStrings.startupDatabaseTooNewMessage,
        databasePath: paths.databaseFile.path,
      ),
    );
  } catch (error, stackTrace) {
    await database?.close();
    AppLogger.log.severe('Could not open the database', error, stackTrace);
    return StartupResult.failed(
      StartupFailure(
        kind: StartupFailureKind.cannotOpen,
        message: MoriStrings.startupCannotOpenMessage,
        databasePath: paths.databaseFile.path,
      ),
    );
  }

  // Housekeeping only: a failed sweep is logged and startup still succeeds.
  try {
    final cache = DriftFetchCacheRepository(
      database,
      clock: effectiveClock,
      cacheDirectory: paths.httpCache,
    );
    if (runSweep != null) {
      await runSweep(cache);
    } else {
      await cache.sweep();
    }
  } catch (error, stackTrace) {
    AppLogger.log.warning(
      'Fetch cache sweep failed; continuing startup',
      error,
      stackTrace,
    );
  }

  return StartupResult.ready(database);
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
