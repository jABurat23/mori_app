import '../entities/source.dart';

/// Installed source adapters.
abstract interface class SourceRepository {
  /// Installed sources, alphabetically by display name.
  Stream<List<Source>> watchInstalled();

  /// One source, or `null` when it is not installed.
  Future<Source?> find(String sourceId);

  /// Inserts a new source or updates the existing row.
  Future<void> upsert(Source source);

  /// Hides or shows a source without touching library data.
  Future<void> setEnabled(String sourceId, {required bool enabled});

  /// Deletes an unreferenced source.
  ///
  /// Throws [SourceInUseException] when any title still points at it. Disable it
  /// instead.
  Future<void> remove(String sourceId);
}
