/// The user's relationship with a title (`docs/DATABASE.md` A3.6).
enum LibraryStatus {
  reading('reading'),
  completed('completed'),
  onHold('on_hold'),
  planToRead('plan_to_read'),
  dropped('dropped');

  const LibraryStatus(this.storageValue);

  /// The value stored in `library_entries.status`.
  final String storageValue;

  /// Parses a stored value. Values outside the schema's CHECK list throw.
  static LibraryStatus parse(String value) {
    for (final status in values) {
      if (status.storageValue == value) {
        return status;
      }
    }
    throw ArgumentError.value(value, 'value', 'Unknown library status');
  }
}
