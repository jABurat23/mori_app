import 'mori_data_exception.dart';

/// The same source record is already in the library.
///
/// Duplicate detection is keyed on `(sourceId, sourceMangaKey)`, matching the
/// schema's UNIQUE constraint. Two different sources for one series are a merge
/// operation, not an add.
final class LibraryEntryExistsException extends MoriDataException {
  const LibraryEntryExistsException(this.mangaId)
    : super('Manga "$mangaId" is already in the library');

  /// The existing title that owns the source record.
  final String mangaId;
}
