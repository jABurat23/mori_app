import '../enums/library_status.dart';

/// One library card. The library is a set of titles, not source entries, so
/// there is exactly one row per [mangaId] (`docs/DATABASE.md` A3.6).
final class LibraryEntry {
  const LibraryEntry({
    required this.mangaId,
    this.status = LibraryStatus.planToRead,
    this.isFavorite = false,
    this.sortOrder,
    this.notes,
    required this.addedAt,
    this.lastReadAt,
  });

  final String mangaId;
  final LibraryStatus status;
  final bool isFavorite;

  /// Manual ordering; `null` means automatic.
  final int? sortOrder;

  final String? notes;
  final DateTime addedAt;
  final DateTime? lastReadAt;
}
