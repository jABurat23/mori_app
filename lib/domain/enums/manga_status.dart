/// Publication status of a title (`docs/DATABASE.md` A3.1).
enum MangaStatus {
  unknown('unknown'),
  ongoing('ongoing'),
  completed('completed'),
  hiatus('hiatus'),
  cancelled('cancelled');

  const MangaStatus(this.storageValue);

  /// The value stored in `manga.status`.
  final String storageValue;

  /// Parses a stored value. Values outside the schema's CHECK list throw.
  static MangaStatus parse(String value) {
    for (final status in values) {
      if (status.storageValue == value) {
        return status;
      }
    }
    throw ArgumentError.value(value, 'value', 'Unknown manga status');
  }
}
