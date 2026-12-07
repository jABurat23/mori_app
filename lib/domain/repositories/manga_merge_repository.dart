import '../entities/manga.dart';

/// Merges duplicate titles that the user follows on multiple sources.
///
/// Merging moves source records; it never deletes chapters, progress or
/// bookmarks.
abstract interface class MangaMergeRepository {
  /// Titles that share a normalised title and author, each inner list holding
  /// two or more candidates.
  Future<List<List<Manga>>> findDuplicateGroups();

  /// Moves every source record from [mergeMangaId] to [keepMangaId], then
  /// deletes the now-empty duplicate title.
  ///
  /// Chapters, progress and bookmarks move with their source record. The kept
  /// title's library entry wins; the duplicate's entry is removed with it.
  Future<void> merge({
    required String keepMangaId,
    required String mergeMangaId,
  });
}
