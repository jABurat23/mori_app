import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/common.dart' show CommonDatabase;
import 'package:sqlite3/sqlite3.dart' show Database;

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

/// `<ApplicationSupportDirectory>/mori.sqlite`.
///
/// Resolved explicitly and passed to drift, instead of relying on drift_flutter's
/// default documents directory.
Future<File> resolveDatabaseFile() async {
  final directory = await getApplicationSupportDirectory();
  return File(p.join(directory.path, 'mori.sqlite'));
}

/// `<ApplicationSupportDirectory>/backups`, next to the database file.
Directory resolveBackupDirectory(File databaseFile) {
  return Directory(p.join(databaseFile.parent.path, 'backups'));
}
