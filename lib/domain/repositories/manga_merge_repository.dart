import '../read_models/duplicate_group.dart';

/// Merges duplicate titles that the user follows on multiple sources.
///
/// Merging moves source records; it never deletes chapters, progress or
/// bookmarks.
abstract interface class MangaMergeRepository {
  /// Titles that share a normalised title, each group holding two or more
  /// candidates.
  ///
  /// Grouping deliberately ignores author; [DuplicateGroup.authorsDiffer] is
  /// true when the credits disagree so the UI can warn before merging.
  Future<List<DuplicateGroup>> findDuplicateGroups();

  /// Moves every source record from [mergeMangaId] to [keepMangaId], then
  /// deletes the now-empty duplicate title.
  ///
  /// Chapters, progress and bookmarks move with their source record. Library
  /// entries are combined rather than discarded: favourite is OR-ed, the kept
  /// card's notes come first with the duplicate's appended when different,
  /// `addedAt` keeps the earlier date, `lastReadAt` the later one, and the kept
  /// card's shelf and manual order win. Alt titles are unioned and the
  /// duplicate's own title is kept as an alternative name when it differs; no
  /// other metadata is rewritten. The duplicate's cover file is deleted after
  /// commit when nothing else references it.
  Future<void> merge({
    required String keepMangaId,
    required String mergeMangaId,
  });
}
