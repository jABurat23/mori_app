import 'dart:async';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:window_manager/window_manager.dart';

import '../core/database/app_database.dart';
import '../core/database/connection.dart';
import '../core/database/pre_migration_backup.dart';
import '../core/l10n/mori_strings.dart';
import '../core/logging/app_logger.dart';
import '../core/utilities/clock.dart';
import '../core/utilities/id_generator.dart';
import '../core/utilities/single_instance.dart';
import '../data/local/local_library_service.dart';
import '../data/repositories/drift_chapter_repository.dart';
import '../data/repositories/drift_fetch_cache_repository.dart';
import '../data/repositories/drift_library_repository.dart';
import '../data/repositories/drift_settings_repository.dart';
import '../data/repositories/drift_source_repository.dart';
import '../data/sources/local/local_source.dart';
import '../dev/demo_data.dart';
import '../domain/repositories/fetch_cache_repository.dart';
import 'mori_app.dart';
import 'providers/data_providers.dart';
import 'shell/window_material.dart';
import 'startup_failure_app.dart';
import 'startup_result.dart';
import 'theme/spacing.dart';
import 'theme/theme_mode.dart';

/// Keeps the window's close listener alive for the app's lifetime; a local
/// would be garbage-collected and the window would close with an open
/// database. `window_manager` hands back a plain int listener id.
int? _windowCloseListenerId;

/// Everything that must happen before the first frame.
///
/// Order matters: logging first (so failures below are recorded), then the single
/// instance lock (so a second window never opens the database), then the window,
/// then the database.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Paths come first because the log directory is one of them; the logger is the
  // first thing that can report a failure in everything after it.
  final paths = moriDemoEnabled
      ? await _demoDataPaths()
      : await DataPaths.resolve();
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
  // lands, so the platform brightness is the correct initial guess — unless the
  // debug-only `MORI_THEME` define pins a mode for inspection.
  final initialMode = initialThemeMode;
  final initialDark = switch (initialMode) {
    ThemeMode.light => false,
    ThemeMode.dark => true,
    ThemeMode.system =>
      PlatformDispatcher.instance.platformBrightness == Brightness.dark,
  };
  await MoriWindowMaterial.initialize(isDark: initialDark);

  final startup = await prepareStartup(paths: paths);

  // The runner shows the window from its first-frame callback, so nothing here calls
  // `show()`: doing so would present an empty window before Flutter has painted.
  switch (startup) {
    case StartupReady(:final database):
      if (moriDemoEnabled) {
        try {
          if (await seedDemoDatabase(database)) {
            AppLogger.log.info('Demo library seeded into MORI-demo');
          }
          final folder = await seedDemoLocalLibrary(database, paths: paths);
          if (folder != null) {
            AppLogger.log.info('Demo manga folder ready at $folder');
          }
        } catch (error, stackTrace) {
          AppLogger.log.severe(
            'Demo seeding failed; starting with the existing data',
            error,
            stackTrace,
          );
        }
      }
      await _installCloseHook(database);
      _refreshLocalLibraryInBackground(database, paths);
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

/// Kicks off the Local Files refresh without blocking the first frame.
///
/// Built directly on the opened [database] (the providers are not readable
/// before `runApp`). [LocalLibraryService.refreshInBackground] is a no-op
/// when no local root is configured and logs — never throws — on failure.
void _refreshLocalLibraryInBackground(AppDatabase database, DataPaths paths) {
  const clock = SystemClock();
  final settings = DriftSettingsRepository(database, clock: clock);
  final service = LocalLibraryService(
    source: LocalSource(settingsRepository: settings),
    library: DriftLibraryRepository(
      database,
      ids: const UuidV7Generator(),
      clock: clock,
    ),
    chapters: DriftChapterRepository(
      database,
      ids: const UuidV7Generator(),
      clock: clock,
    ),
    settings: settings,
    sources: DriftSourceRepository(database, clock: clock),
    paths: paths,
    clock: clock,
    ids: const UuidV7Generator(),
  );
  unawaited(service.refreshInBackground());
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
    // Belt-and-braces for 0.8.1: `hidden` already means "no title bar and no
    // window control buttons", but the runner creates the window with
    // `WS_OVERLAPPEDWINDOW` (which includes WS_CAPTION), so the native buttons
    // exist until nativeapi restyles. This documented switch makes sure DWM
    // can never draw its own buttons over the custom strip; it cannot affect
    // dragging, Aero snap, resizing or Alt+Space, which need WS_THICKFRAME,
    // WS_MINIMIZEBOX/WS_MAXIMIZEBOX and WS_SYSMENU, not WS_CAPTION.
    ..isWindowControlButtonsVisible = false
    ..minimumSize = MoriSpacing.minimumWindowSize.toNative()
    ..center();

  window.setCornerPreference(WindowCornerPreference.round);
  window.setSize(MoriSpacing.designWindowSize.toNative(), false);
}

/// Demo builds keep their data in a separate folder so a demo run can never
/// touch a real library, not even when the user forgets to clear it.
Future<DataPaths> _demoDataPaths() async {
  final localAppData = Platform.environment['LOCALAPPDATA'];
  final fallback =
      localAppData ?? (await getApplicationSupportDirectory()).path;
  final root = Directory(p.join(fallback, 'MORI-demo'));
  await root.create(recursive: true);
  return DataPaths(root);
}

/// window_manager 0.7.2 exposes `WindowCloseRequestedEvent` with a deferrable
/// `EventRequest`. We defer, close the database with a hard timeout, then accept.
///
/// A stuck close must never trap the window: on any failure we accept anyway and
/// let the OS reap the process. The trade-off is a database that may not have
/// closed cleanly after a hang, which SQLite recovers from on the next open.
Future<void> _installCloseHook(AppDatabase database) async {
  final Window? window;
  try {
    window = WindowManager.instance.getCurrent();
  } catch (error, stackTrace) {
    AppLogger.log.warning(
      'No native window; skipping the close hook',
      error,
      stackTrace,
    );
    return;
  }
  if (window == null) {
    return;
  }

  final existing = _windowCloseListenerId;
  if (existing != null) window.removeListener(existing);
  _windowCloseListenerId = window.addListener((event) async {
    if (event is! WindowCloseRequestedEvent) return;
    final decision = event.request.defer();
    if (decision == null) return;
    try {
      await database.close().timeout(const Duration(seconds: 2));
      decision.accept();
    } catch (error, stackTrace) {
      AppLogger.log.warning(
        'Database close failed; accepting close anyway',
        error,
        stackTrace,
      );
      decision.accept();
    }
  });
}
