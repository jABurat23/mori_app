import '../entities/chapter.dart';
import '../entities/chapter_progress.dart';
import '../entities/reader_page.dart';
import '../read_models/sync_result.dart';
import '../value_objects/page_cache_status.dart';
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
  /// than keeping a stale row. Returns how many chapters were inserted,
  /// updated or left unchanged.
  Future<SyncResult> upsertChapters(
    String mangaSourceId,
    List<ChapterDraft> chapters,
  );

  /// Progress for one chapter, or `null` when it has never been opened.
  Future<ChapterProgress?> progressFor(String chapterId);

  /// Live progress for the reader.
  Stream<ChapterProgress?> watchProgress(String chapterId);

  /// Creates or updates progress, stamping `updatedAt` from the repository
  /// clock.
  ///
  /// Read state is sticky: once a chapter is read, a later write with
  /// `isRead: false` cannot unread it. Use [setRead] to clear it deliberately.
  /// The owning library card's `lastReadAt` is updated in the same
  /// transaction, so home and updates ordering never lag behind progress.
  Future<void> saveProgress(
    String chapterId, {
    required bool isRead,
    required ReadingProgress progress,
  });

  /// Marks a chapter read, or returns it to unread.
  ///
  /// Marking read keeps any existing page position. Marking unread deletes the
  /// `chapter_state` row, which is how the schema represents "never opened".
  Future<void> setRead(String chapterId, {required bool isRead});

  /// Resolved pages, ordered by index.
  Future<List<ReaderPage>> pagesFor(String chapterId);

  /// Whether the stored page list can still be trusted.
  ///
  /// Applies the source's page TTL (`sources.config.pageUrlTtlMinutes`,
  /// default 15 minutes) and never ages out local files. Throws
  /// `EntityNotFoundException` for an unknown chapter.
  Future<PageCacheStatus> pageCacheStatus(String chapterId);

  /// Replaces the page list for a chapter atomically.
  ///
  /// Rows are merged by `pageIndex` instead of deleted and reinserted. When the
  /// URL at an index is unchanged, stored `width`/`height`/`byteSize` survive
  /// the re-resolve; when the URL changes, those dimensions belong to the old
  /// image and are discarded. Page indexes absent from [pages] are removed.
  Future<void> replacePages(String chapterId, List<ReaderPage> pages);

  /// Records measured dimensions for a page already resolved by [replacePages].
  ///
  /// Width and height must be positive; [byteSize], when supplied, must be too.
  /// Throws `EntityNotFoundException` when the chapter/page pair does not exist.
  Future<void> setPageDimensions(
    String chapterId,
    int pageIndex, {
    required int width,
    required int height,
    int? byteSize,
  });
}
