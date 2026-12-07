import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

/// Thrown when the database on disk was written by a newer build.
///
/// The file is never opened with Drift in this case — opening would let an older
/// build run against a schema it does not understand.
class DatabaseTooNewException implements Exception {
  const DatabaseTooNewException({
    required this.databaseVersion,
    required this.targetVersion,
  });

  /// `PRAGMA user_version` found in the file.
  final int databaseVersion;

  /// Schema version this build supports.
  final int targetVersion;

  @override
  String toString() =>
      'DatabaseTooNewException: the database is at schema version '
      '$databaseVersion, but this build supports $targetVersion. Refusing to '
      'open it.';
}

/// Copies an older database into [backupDir] with `VACUUM INTO` before it opens.
///
/// Returns `null` when there is nothing to do:
/// - the file does not exist yet,
/// - it is an empty/uninitialised database (`user_version == 0`), or
/// - it already matches [targetVersion].
///
/// Throws [DatabaseTooNewException] when the file is newer than [targetVersion].
///
/// `VACUUM INTO` is used instead of a file copy because a copy of the main file
/// alone can miss committed pages that still live in the WAL.
Future<File?> backupIfUpgrading({
  required File dbFile,
  required int targetVersion,
  required Directory backupDir,
}) async {
  if (!await dbFile.exists()) {
    return null;
  }

  final raw = sqlite3.open(dbFile.path);
  try {
    final from =
        raw.select('PRAGMA user_version;').first['user_version'] as int;

    if (from == 0 || from == targetVersion) {
      return null;
    }
    if (from > targetVersion) {
      throw DatabaseTooNewException(
        databaseVersion: from,
        targetVersion: targetVersion,
      );
    }

    await backupDir.create(recursive: true);
    final target = File(p.join(backupDir.path, 'pre-migration-v$from.db'));

    // `VACUUM INTO` fails if the target exists. Remove a previous backup and any
    // stale WAL/SHM beside it before writing the new one.
    for (final suffix in const ['', '-wal', '-shm']) {
      final stale = File('${target.path}$suffix');
      if (await stale.exists()) {
        await stale.delete();
      }
    }

    // Single-quoted SQL string: double any apostrophe in the path.
    final escapedPath = target.path.replaceAll("'", "''");
    raw.execute("VACUUM INTO '$escapedPath';");

    return target;
  } finally {
    raw.close();
  }
}
