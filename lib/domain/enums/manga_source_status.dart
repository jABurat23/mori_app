/// Health of one title-to-source link (`docs/DATABASE.md` A3.3).
enum MangaSourceStatus {
  ok('ok'),
  stale('stale'),
  unavailable('unavailable');

  const MangaSourceStatus(this.storageValue);

  /// The value stored in `manga_sources.status`.
  final String storageValue;

  /// Parses a stored value. Values outside the schema's CHECK list throw.
  static MangaSourceStatus parse(String value) {
    for (final status in values) {
      if (status.storageValue == value) {
        return status;
      }
    }
    throw ArgumentError.value(value, 'value', 'Unknown manga source status');
  }
}
