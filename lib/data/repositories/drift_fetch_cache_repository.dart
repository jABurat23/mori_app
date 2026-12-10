import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../../core/database/app_database.dart';
import '../../core/utilities/clock.dart';
import '../../domain/entities/cached_response.dart';
import '../../domain/read_models/sweep_result.dart';
import '../../domain/repositories/fetch_cache_repository.dart';
import '../mappers/fetch_cache_mapper.dart';

/// Largest body stored inline in `source_fetch_cache.body_inline`.
const int _inlineBodyLimit = 64 * 1024;

/// File extension of every file this cache owns. Nothing else is ever deleted.
const String _cacheFileExtension = '.bin';

/// Disk-backed [FetchCacheRepository].
///
/// Bodies up to 64 KiB that decode as UTF-8 live in `body_inline`; everything
/// else is written to `<cacheDirectory>/<cacheKey>.bin` and only the file name
/// is stored. The file is written before the row so a failed row never points
/// at missing bytes, and a rolled-back insert removes its new file.
///
/// `body_path` is treated as untrusted: only a plain `.bin` file name is ever
/// joined to the cache directory. Anything containing a path separator, `..` or
/// a drive colon is dangling, is never read, and is deleted as a row (never as
/// a file), so a poisoned row cannot reach outside the directory.
final class DriftFetchCacheRepository implements FetchCacheRepository {
  DriftFetchCacheRepository(
    this._db, {
    required this.clock,
    required this.cacheDirectory,
  });

  final AppDatabase _db;
  final Clock clock;
  final Directory cacheDirectory;

  @override
  Future<void> put(CachedResponse response) async {
    final inline = _inlineText(response.body);
    final fileName = inline == null ? _fileNameFor(response.cacheKey) : null;

    File? writtenFile;
    if (fileName != null) {
      final file = File(p.join(_directory().path, fileName));
      await file.writeAsBytes(response.body, flush: true);
      writtenFile = file;
    }

    String? previousPath;
    try {
      await _db.transaction(() async {
        final existing =
            await (_db.select(_db.sourceFetchCache)
                  ..where((t) => t.cacheKey.equals(response.cacheKey)))
                .getSingleOrNull();
        previousPath = existing?.bodyPath;

        await _db
            .into(_db.sourceFetchCache)
            .insertOnConflictUpdate(
              response.toCompanion(bodyInline: inline, bodyPath: fileName),
            );
      });
    } catch (_) {
      // The row never landed, so the file it would have referenced must not
      // survive on its own.
      if (writtenFile != null) {
        await _deleteFile(writtenFile);
      }
      rethrow;
    }

    // The row now points somewhere else: drop the file it used to own. When the
    // name is unchanged the write above already replaced its contents.
    if (previousPath != null && previousPath != fileName) {
      await _deleteNamedFile(previousPath);
    }
  }

  @override
  Future<CachedResponse?> get(String cacheKey) async {
    final row = await (_db.select(
      _db.sourceFetchCache,
    )..where((t) => t.cacheKey.equals(cacheKey))).getSingleOrNull();
    if (row == null) {
      return null;
    }

    final bodyPath = row.bodyPath;
    if (bodyPath != null) {
      if (!_isManagedFileName(bodyPath)) {
        // Poisoned or foreign path: never follow it, behave as a cache miss.
        return null;
      }
      final file = File(p.join(_directory().path, bodyPath));
      if (!await file.exists()) {
        return null;
      }
      return row.toEntity(body: await file.readAsBytes());
    }

    final inline = row.bodyInline;
    if (inline == null) {
      return null;
    }
    return row.toEntity(body: Uint8List.fromList(utf8.encode(inline)));
  }

  @override
  Future<void> deleteForSource(String sourceId) async {
    final rows = await (_db.select(
      _db.sourceFetchCache,
    )..where((t) => t.sourceId.equals(sourceId))).get();

    await _db.transaction(() async {
      await (_db.delete(
        _db.sourceFetchCache,
      )..where((t) => t.sourceId.equals(sourceId))).go();
    });

    for (final row in rows) {
      await _deleteNamedFile(row.bodyPath);
    }
  }

  @override
  Future<SweepResult> sweep({
    int maxBytes = 256 * 1024 * 1024,
    Duration orphanGrace = const Duration(minutes: 10),
  }) async {
    var result = const SweepResult();

    result = await _removeExpired(result);
    result = await _removeOrphanFiles(result, orphanGrace);
    result = await _removeDanglingRows(result);
    result = await _evictToCap(result, maxBytes);
    return result;
  }

  /// Pass 1: rows whose `expires_at` is strictly before now, with their files.
  Future<SweepResult> _removeExpired(SweepResult result) async {
    final cutoff = clock.now().millisecondsSinceEpoch;
    final rows =
        await (_db.select(_db.sourceFetchCache)..where(
              (t) =>
                  t.expiresAt.isNotNull() &
                  t.expiresAt.isSmallerThanValue(cutoff),
            ))
            .get();
    if (rows.isEmpty) {
      return result;
    }

    final bytes = _storedBytes(rows);
    await _db.transaction(() async {
      await (_db.delete(_db.sourceFetchCache)..where(
            (t) =>
                t.expiresAt.isNotNull() &
                t.expiresAt.isSmallerThanValue(cutoff),
          ))
          .go();
    });
    for (final row in rows) {
      await _deleteNamedFile(row.bodyPath);
    }

    return result.copyWith(
      expiredRows: rows.length,
      bytesFreed: result.bytesFreed + bytes,
    );
  }

  /// Pass 2: `.bin` files no row references, except files written within
  /// [orphanGrace]. Non-`.bin` files are untouched.
  Future<SweepResult> _removeOrphanFiles(
    SweepResult result,
    Duration orphanGrace,
  ) async {
    final directory = _directory();
    if (!await directory.exists()) {
      return result;
    }

    final cutoff = clock.now().subtract(orphanGrace);
    final rows = await _db.select(_db.sourceFetchCache).get();
    final referenced = <String>{
      for (final row in rows)
        if (row.bodyPath != null && _isManagedFileName(row.bodyPath!))
          row.bodyPath!,
    };

    var removed = 0;
    var bytes = 0;
    for (final entity in directory.listSync(followLinks: false)) {
      if (entity is! File) {
        continue;
      }
      final name = p.basename(entity.path);
      if (!name.endsWith(_cacheFileExtension)) {
        // Never delete a file this cache does not own.
        continue;
      }
      if (referenced.contains(name)) {
        continue;
      }
      if (await _isTooYoungToDelete(entity, cutoff)) {
        // A body is written before its row; give the row write time to land.
        continue;
      }
      final length = await _fileLength(name);
      if (await _deleteFile(entity)) {
        removed += 1;
        bytes += length;
      }
    }

    return result.copyWith(
      orphanFiles: removed,
      bytesFreed: result.bytesFreed + bytes,
    );
  }

  /// A file whose modified time cannot be read is treated as young: do not delete.
  static Future<bool> _isTooYoungToDelete(File file, DateTime cutoff) async {
    try {
      final modified = (await file.stat()).modified;
      return modified.isAfter(cutoff);
    } on FileSystemException {
      return true;
    }
  }

  /// Pass 3: rows whose `body_path` is missing or not a plain file name.
  Future<SweepResult> _removeDanglingRows(SweepResult result) async {
    final directory = _directory();
    final rows = await (_db.select(
      _db.sourceFetchCache,
    )..where((t) => t.bodyPath.isNotNull())).get();

    final dangling = <FetchCacheData>[];
    for (final row in rows) {
      final bodyPath = row.bodyPath!;
      if (!_isManagedFileName(bodyPath)) {
        dangling.add(row);
        continue;
      }
      final file = File(p.join(directory.path, bodyPath));
      if (!await file.exists()) {
        dangling.add(row);
      }
    }
    if (dangling.isEmpty) {
      return result;
    }

    final keys = <String>[for (final row in dangling) row.cacheKey];
    final bytes = _inlineBytes(dangling);
    await _db.transaction(() async {
      await (_db.delete(
        _db.sourceFetchCache,
      )..where((t) => t.cacheKey.isIn(keys))).go();
    });

    return result.copyWith(
      danglingRows: dangling.length,
      bytesFreed: result.bytesFreed + bytes,
    );
  }

  /// Pass 4: oldest file-backed rows first, stopping as soon as the referenced
  /// files fit in [maxBytes].
  Future<SweepResult> _evictToCap(SweepResult result, int maxBytes) async {
    final rows =
        await (_db.select(_db.sourceFetchCache)
              ..where((t) => t.bodyPath.isNotNull())
              ..orderBy([
                (t) => OrderingTerm.asc(t.fetchedAt),
                (t) => OrderingTerm.asc(t.cacheKey),
              ]))
            .get();
    if (rows.isEmpty) {
      return result;
    }

    var total = 0;
    for (final row in rows) {
      total += await _fileLength(row.bodyPath);
    }
    if (total <= maxBytes) {
      return result;
    }

    var evicted = 0;
    var bytes = 0;
    for (final row in rows) {
      if (total <= maxBytes) {
        break;
      }
      final length = await _fileLength(row.bodyPath);
      final cacheKey = row.cacheKey;
      final bodyPath = row.bodyPath;
      await _db.transaction(() async {
        await (_db.delete(
          _db.sourceFetchCache,
        )..where((t) => t.cacheKey.equals(cacheKey))).go();
      });
      await _deleteNamedFile(bodyPath);
      total -= length;
      bytes += length;
      evicted += 1;
    }

    return result.copyWith(
      evictedRows: evicted,
      bytesFreed: result.bytesFreed + bytes,
    );
  }

  Directory _directory() {
    if (!cacheDirectory.existsSync()) {
      cacheDirectory.createSync(recursive: true);
    }
    return cacheDirectory;
  }

  /// The body as text when it fits inline, otherwise `null` (store a file).
  static String? _inlineText(Uint8List body) {
    if (body.length > _inlineBodyLimit) {
      return null;
    }
    try {
      return utf8.decode(body);
    } on FormatException {
      return null;
    }
  }

  /// `<cacheKey>.bin`, rejecting a key that would escape the directory.
  static String _fileNameFor(String cacheKey) {
    final name = '$cacheKey$_cacheFileExtension';
    if (!_isPlainFileName(name)) {
      throw ArgumentError.value(
        cacheKey,
        'cacheKey',
        'must be a plain file name without separators or ".."',
      );
    }
    return name;
  }

  /// A body_path is usable only when it is a plain file name.
  static bool _isPlainFileName(String name) {
    if (name.isEmpty) {
      return false;
    }
    if (name.contains('..')) {
      return false;
    }
    if (name.contains('/') || name.contains('\\')) {
      return false;
    }
    if (name.contains(':')) {
      return false;
    }
    return p.basename(name) == name;
  }

  /// Only owned `.bin` files may be deleted or read from disk.
  static bool _isManagedFileName(String name) =>
      name.endsWith(_cacheFileExtension) && _isPlainFileName(name);

  int _storedBytes(List<FetchCacheData> rows) {
    var total = 0;
    for (final row in rows) {
      final bodyPath = row.bodyPath;
      if (bodyPath != null) {
        total += _fileLengthSync(bodyPath);
      } else {
        total += _inlineByteLength(row.bodyInline);
      }
    }
    return total;
  }

  static int _inlineBytes(List<FetchCacheData> rows) {
    var total = 0;
    for (final row in rows) {
      total += _inlineByteLength(row.bodyInline);
    }
    return total;
  }

  static int _inlineByteLength(String? bodyInline) =>
      bodyInline == null ? 0 : utf8.encode(bodyInline).length;

  Future<int> _fileLength(String? name) async {
    if (name == null || !_isManagedFileName(name)) {
      return 0;
    }
    final file = File(p.join(cacheDirectory.path, name));
    try {
      return await file.length();
    } on FileSystemException {
      return 0;
    }
  }

  int _fileLengthSync(String name) {
    if (!_isManagedFileName(name)) {
      return 0;
    }
    try {
      return File(p.join(cacheDirectory.path, name)).lengthSync();
    } on FileSystemException {
      return 0;
    }
  }

  Future<void> _deleteNamedFile(String? name) async {
    if (name == null || !_isManagedFileName(name)) {
      // Never follow a poisoned path, and never delete a non-owned file.
      return;
    }
    await _deleteFile(File(p.join(cacheDirectory.path, name)));
  }

  /// Best effort: a locked or already-missing file must not fail the caller.
  static Future<bool> _deleteFile(File file) async {
    try {
      if (await file.exists()) {
        await file.delete();
      }
      return true;
    } on FileSystemException {
      return false;
    }
  }
}
