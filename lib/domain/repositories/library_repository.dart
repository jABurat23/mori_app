import '../commands/library_addition.dart';
import '../commands/source_link_addition.dart';
import '../entities/manga_source.dart';
import '../enums/library_status.dart';
import '../read_models/library_item.dart';

/// Library reads and writes.
///
/// The library is a set of titles, so every method is keyed on `mangaId`, not on
/// a source record.
abstract interface class LibraryRepository {
  /// Library cards, most recently read first, then newest additions.
  ///
  /// [status] filters by shelf; [favoritesOnly] keeps favourites.
  Stream<List<LibraryItem>> watchLibrary({
    LibraryStatus? status,
    bool favoritesOnly = false,
  });

  /// One card, or `null` when the title is not in the library.
  Future<LibraryItem?> find(String mangaId);

  /// Adds a new title, its first source record, its chapters and its library
  /// entry in one transaction.
  ///
  /// Throws [LibraryEntryExistsException] when the source record already
  /// belongs to a title.
  Future<LibraryItem> add(LibraryAddition addition);

  /// Attaches another source to an existing title and syncs its chapters.
  ///
  /// Idempotent for the same `(mangaId, sourceId, sourceMangaKey)`: it refreshes
  /// the link's `sourceUrl`/`sourceTitle`, re-runs the chapter sync and returns
  /// the same record, never creating a second one. Throws
  /// [LibraryEntryExistsException] when the source record already belongs to a
  /// different title.
  Future<MangaSource> linkSource(SourceLinkAddition addition);

  /// Changes the shelf. Throws `EntityNotFoundException` when absent.
  Future<void> updateStatus(String mangaId, LibraryStatus status);

  /// Sets or clears the favourite flag.
  Future<void> setFavorite(String mangaId, {required bool isFavorite});

  /// Sets or clears the manual order (`null` returns to automatic).
  Future<void> setSortOrder(String mangaId, int? sortOrder);

  /// Sets or clears the private note.
  Future<void> setNotes(String mangaId, String? notes);

  /// Removes the title and, by cascade, its source records, chapters, progress
  /// and bookmarks. Idempotent.
  ///
  /// The title's local cover file is deleted afterwards when no other title
  /// references it. File deletion is best effort: a missing or locked file never
  /// makes the database write fail.
  Future<void> remove(String mangaId);
}
