import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/common.dart' show CommonDatabase;
import 'package:sqlite3/sqlite3.dart' show Database;

/// Folder name of MORI's data root.
///
/// On Windows the root is `%LOCALAPPDATA%\MORI`. Keep this constant in sync with
/// the install/uninstall docs — nothing else hardcodes the folder name.
const String kDataFolderName = 'MORI';

/// Applies the connection-level PRAGMAs to a freshly opened sqlite3 handle.
///
/// This runs in `DriftNativeOptions.setup`, before Drift's `beforeOpen`.
/// `foreign_keys = ON` deliberately stays in `beforeOpen` — that is Drift's
/// documented pattern, and it must run after migrations (`docs/DATABASE.md` §2).
void applyConnectionPragmas(Database raw) {
  raw.execute('PRAGMA journal_mode = WAL;');
  raw.execute('PRAGMA synchronous = NORMAL;');
  raw.execute('PRAGMA busy_timeout = 5000;');
  raw.execute('PRAGMA temp_store = MEMORY;');
}

/// `DriftNativeOptions.setup` adapter.
///
/// `drift_flutter` types the callback as [CommonDatabase], but on native platforms
/// the runtime instance is always the sqlite3 [Database].
void applyConnectionSetup(CommonDatabase db) {
  applyConnectionPragmas(db as Database);
}

/// Resolves the data root and creates it if missing.
///
/// Windows uses `%LOCALAPPDATA%\MORI` — local app data, not roaming, because a
/// library database has no business being synced by a roaming profile.
///
/// Fallback: when `LOCALAPPDATA` is missing or empty (stripped environments,
/// portable builds, CI), and on every non-Windows platform, this returns
/// `getApplicationSupportDirectory()` instead. The fallback keeps tests and
/// future ports working without a second code path elsewhere.
///
/// [environment] is injectable so the Windows branch can be tested without
/// touching the real environment.
Future<Directory> resolveDataDirectory({
  Map<String, String>? environment,
}) async {
  final env = environment ?? Platform.environment;

  if (Platform.isWindows) {
    final localAppData = env['LOCALAPPDATA'];
    if (localAppData != null && localAppData.trim().isNotEmpty) {
      final directory = Directory(p.join(localAppData, kDataFolderName));
      await directory.create(recursive: true);
      return directory;
    }
  }

  final fallback = await getApplicationSupportDirectory();
  await fallback.create(recursive: true);
  return fallback;
}

/// The single source of every path under MORI's data root.
///
/// The layout is documented in `docs/DATABASE.md` §2. Nothing else may hardcode
/// a directory name under the root: if a new file is needed, it gets a getter
/// here so tests and docs have one thing to follow.
final class DataPaths {
  const DataPaths(this.root);

  /// The data root itself (`%LOCALAPPDATA%\MORI` on Windows).
  final Directory root;

  /// `<root>/mori.sqlite`.
  File get databaseFile => File(p.join(root.path, 'mori.sqlite'));

  /// `<root>/backups` — pre-migration copies.
  Directory get backups => Directory(p.join(root.path, 'backups'));

  /// `<root>/cache/http` — disk-backed source responses.
  Directory get httpCache => Directory(p.join(root.path, 'cache', 'http'));

  /// `<root>/logs` — the rotating local log files.
  Directory get logs => Directory(p.join(root.path, 'logs'));

  /// `<root>/covers` — cover files snapshotted at add-time, named
  /// `<mangaId>.<ext>` (`docs/DATABASE.md` §2).
  Directory get covers => Directory(p.join(root.path, 'covers'));

  /// Resolves the root from the environment (see [resolveDataDirectory]).
  static Future<DataPaths> resolve({Map<String, String>? environment}) async {
    return DataPaths(await resolveDataDirectory(environment: environment));
  }
}

/// `<data root>/mori.sqlite`.
///
/// Resolved explicitly and passed to drift, instead of relying on drift_flutter's
/// default documents directory.
Future<File> resolveDatabaseFile({Directory? dataDirectory}) async {
  final directory = dataDirectory ?? await resolveDataDirectory();
  return DataPaths(directory).databaseFile;
}

/// `<data root>/backups`, next to the database file.
Directory resolveBackupDirectory(File databaseFile) {
  return DataPaths(databaseFile.parent).backups;
}
