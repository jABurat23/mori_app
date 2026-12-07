import 'mori_data_exception.dart';

/// A source still has library titles, so deleting it is refused.
///
/// This is invariant #2 in `AGENTS.md`: removing a source never deletes library
/// data. Disable it instead.
final class SourceInUseException extends MoriDataException {
  const SourceInUseException(this.sourceId, this.libraryEntryCount)
    : super(
        'Source "$sourceId" is still referenced by $libraryEntryCount '
        'library entries',
      );

  final String sourceId;

  /// Number of titles that still point at this source.
  final int libraryEntryCount;
}
