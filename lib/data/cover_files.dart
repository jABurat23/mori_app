import 'dart:io';

import '../core/database/app_database.dart';

/// Deletes [path] when no title still references it.
///
/// Cover files are snapshotted at add-time (`docs/DATABASE.md` A3.1), so the
/// database row is the owner. A missing, locked or permission-denied file is
/// ignored: the database write has already committed and must not be reported as
/// failed because of the filesystem.
Future<void> deleteCoverFileIfUnreferenced(AppDatabase db, String? path) async {
  if (path == null || path.trim().isEmpty) {
    return;
  }

  final references =
      await (db.selectOnly(db.manga)
            ..addColumns([db.manga.id])
            ..where(db.manga.coverPath.equals(path)))
          .get();
  if (references.isNotEmpty) {
    return;
  }

  try {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  } on FileSystemException {
    // Best effort. The title is gone from the library either way.
  }
}
