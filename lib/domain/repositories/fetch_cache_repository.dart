import '../entities/cached_response.dart';
import '../read_models/sweep_result.dart';

/// Disk-backed HTTP response cache for source adapters.
///
/// The cache key is supplied by the caller; this layer never hashes or parses
/// URLs. Small valid UTF-8 bodies are stored inline in the database, everything
/// else in `<data root>/cache/http` (`docs/DATABASE.md` §3.11).
abstract interface class FetchCacheRepository {
  /// Stores [response], replacing any row with the same key.
  ///
  /// File-backed bodies are written before the row; a failed row write removes
  /// the new file, and a replaced file is deleted after the row commits.
  Future<void> put(CachedResponse response);

  /// The stored response, or `null` when the row is absent or its file is gone.
  /// A missing file is never an error.
  Future<CachedResponse?> get(String cacheKey);

  /// Removes every cached response of one source and its files.
  Future<void> deleteForSource(String sourceId);

  /// Runs the ordered cleanup passes: expired rows, orphan `.bin` files,
  /// dangling rows, then oldest-first eviction until the referenced files fit
  /// in [maxBytes].
  ///
  /// An unreferenced file modified within [orphanGrace] is left alone: a body is
  /// written before its row, so a sweep running at the same moment must not
  /// delete a file that is about to be referenced.
  Future<SweepResult> sweep({
    int maxBytes = 256 * 1024 * 1024,
    Duration orphanGrace = const Duration(minutes: 10),
  });
}
