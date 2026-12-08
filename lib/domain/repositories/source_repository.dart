import '../entities/source.dart';

/// Installed source adapters.
abstract interface class SourceRepository {
  /// Installed sources, alphabetically by display name.
  Stream<List<Source>> watchInstalled();

  /// One source, or `null` when it is not installed.
  Future<Source?> find(String sourceId);

  /// Inserts a new source or refreshes an existing source's metadata.
  ///
  /// An existing row keeps its `enabled` flag and `installedAt`: reinstalling
  /// or updating an adapter must not re-enable a source the user disabled.
  Future<void> upsert(Source source);

  /// Installs the two built-in sources (`local` and `mangadex`) if missing.
  ///
  /// Safe to call at every start. Existing rows are left untouched — not even
  /// their metadata is refreshed — so a disabled built-in stays disabled and
  /// its original install time survives.
  Future<void> ensureBuiltinSources();

  /// Hides or shows a source without touching library data.
  Future<void> setEnabled(String sourceId, {required bool enabled});

  /// Deletes an unreferenced source.
  ///
  /// Throws [SourceInUseException] when any title still points at it. Disable it
  /// instead.
  Future<void> remove(String sourceId);
}
