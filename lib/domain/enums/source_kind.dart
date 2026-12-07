/// Where a source adapter comes from (`docs/DATABASE.md` A3.2).
///
/// Third-party extensions are deliberately not implemented; [extension] exists
/// so the schema and the enum stay honest about the planned shape.
enum SourceKind {
  builtin('builtin'),
  local('local'),
  extension('extension');

  const SourceKind(this.storageValue);

  /// The value stored in `sources.kind`.
  final String storageValue;

  /// Parses a stored value. Values outside the schema's CHECK list throw.
  static SourceKind parse(String value) {
    for (final kind in values) {
      if (kind.storageValue == value) {
        return kind;
      }
    }
    throw ArgumentError.value(value, 'value', 'Unknown source kind');
  }
}
