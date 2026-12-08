/// Counts produced by a chapter sync.
///
/// `inserted` are chapters seen for the first time, `updated` are existing
/// chapters whose metadata changed, and `unchanged` are existing chapters whose
/// metadata matched the source. Every returned chapter still gets a fresh
/// `fetched_at`, even when it is counted as unchanged: the fetch happened.
final class SyncResult {
  const SyncResult({this.inserted = 0, this.updated = 0, this.unchanged = 0});

  const SyncResult.empty() : inserted = 0, updated = 0, unchanged = 0;

  final int inserted;
  final int updated;
  final int unchanged;

  /// Number of chapters in the source's current list.
  int get total => inserted + updated + unchanged;

  @override
  bool operator ==(Object other) =>
      other is SyncResult &&
      other.inserted == inserted &&
      other.updated == updated &&
      other.unchanged == unchanged;

  @override
  int get hashCode => Object.hash(inserted, updated, unchanged);

  @override
  String toString() =>
      'SyncResult(inserted: $inserted, updated: $updated, '
      'unchanged: $unchanged)';
}
