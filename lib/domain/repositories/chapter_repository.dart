import '../entities/chapter.dart';
import '../entities/chapter_progress.dart';
import '../entities/reader_page.dart';
import '../value_objects/reading_progress.dart';

/// Chapter lists, progress and resolved pages.
///
/// Chapters belong to a source record (`mangaSourceId`), never directly to a
/// title. The reader consumes [ReaderPage] values only.
abstract interface class ChapterRepository {
  /// Chapters for one source record, ordered by parsed number then display
  /// label, unknown numbers last.
  Stream<List<Chapter>> watchChapters(String mangaSourceId);

  /// Snapshot read of the same list.
  Future<List<Chapter>> chaptersFor(String mangaSourceId);

  /// Inserts new chapters and updates existing ones by
  /// `(mangaSourceId, sourceChapterKey)`.
  ///
  /// Existing ids are preserved so progress and bookmarks survive a refresh.
  /// Chapters that disappear upstream are not deleted; losing progress is worse
  /// than keeping a stale row.
  Future<void> upsertChapters(
    String mangaSourceId,
    List<ChapterDraft> chapters,
  );

  /// Progress for one chapter, or `null` when it has never been opened.
  Future<ChapterProgress?> progressFor(String chapterId);

  /// Live progress for the reader.
  Stream<ChapterProgress?> watchProgress(String chapterId);

  /// Creates or updates progress, stamping `updatedAt` from the repository
  /// clock.
  Future<void> saveProgress(
    String chapterId, {
    required bool isRead,
    required ReadingProgress progress,
  });

  /// Resolved pages, ordered by index.
  Future<List<ReaderPage>> pagesFor(String chapterId);

  /// Replaces the page list for a chapter atomically.
  ///
  /// Page URLs may expire; a re-resolve replaces the whole list rather than
  /// patching entries.
  Future<void> replacePages(String chapterId, List<ReaderPage> pages);
}
