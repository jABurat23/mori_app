/// The configured Local Files root folder.
const String settingsKeyLocalRoot = 'local.rootPath';

/// Typed key/value settings (`docs/DATABASE.md` §3.10).
///
/// The storage layer stays a string map; callers own the meaning of each key.
/// Writes are single transactions: a value and its `updatedAt` stamp commit
/// together or not at all.
abstract interface class SettingsRepository {
  /// The stored value for [key], or `null` when unset.
  Future<String?> get(String key);

  /// Stores [value] under [key], stamping `updatedAt` from the injected clock.
  Future<void> set(String key, String value);

  /// Removes [key]. Removing an unset key is a no-op.
  Future<void> remove(String key);

  /// The stored value for [key], re-emitted on every write to that key.
  Stream<String?> watch(String key);
}
