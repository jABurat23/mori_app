import '../entities/bookmark.dart';
import '../read_models/bookmark_with_context.dart';

/// Bookmarks: saved pages inside a chapter.
///
/// A bookmark belongs to a chapter, and its title is derived through
/// `chapters` → `manga_sources` (`docs/DATABASE.md` §3.9). The schema has no
/// unique index on `(chapter_id, page_index)`, so [add] enforces that pair being
/// unique.
abstract interface class BookmarkRepository {
  /// Saves a page, or updates the existing bookmark at the same position.
  ///
  /// The chapter must exist (`EntityNotFoundException`); [pageIndex] must be
  /// >= 0 (`ArgumentError`). Idempotent per `(chapterId, pageIndex)`: when a
  /// bookmark already exists there, [note] and [thumbnailPath] replace the
  /// stored values only when supplied, and the existing bookmark is returned.
  Future<Bookmark> add({
    required String chapterId,
    required int pageIndex,
    String? note,
    String? thumbnailPath,
  });

  /// Replaces the note; `null` clears it. Throws `EntityNotFoundException` for
  /// an unknown id.
  Future<void> updateNote(String id, String? note);

  /// Deletes a bookmark. Idempotent: an unknown id is not an error.
  Future<void> remove(String id);

  /// Bookmarks for one chapter, ordered by page index.
  Stream<List<Bookmark>> watchForChapter(String chapterId);

  /// Every bookmark of one title, newest first (`createdAt` DESC, then id),
  /// with the chapter label and the source record's id.
  Stream<List<BookmarkWithContext>> watchForManga(String mangaId);
}
