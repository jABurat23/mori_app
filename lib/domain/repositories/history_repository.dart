import '../read_models/continue_entry.dart';
import '../read_models/history_entry.dart';

/// Reading history and the Continue Reading shelf.
///
/// Both are read models over the `reading_history` view
/// (`docs/DATABASE.md` §3.8), which is derived from `chapter_state`. Nothing
/// here writes.
///
/// **There is no clear-history method.** Deleting the rows behind the view
/// would delete read marks, so a clear button needs a separate append-only
/// timeline table (and a schema version) before it can exist.
abstract interface class HistoryRepository {
  /// Every touched chapter, most recent first (`readAt` DESC, then
  /// `chapterId`).
  Stream<List<HistoryEntry>> watchRecent({int limit = 50});

  /// One entry per library title, taken from its most recently touched chapter
  /// and ordered by `readAt` DESC.
  ///
  /// An unread chapter resumes with its stored page and fraction. A read
  /// chapter that has a later chapter with a higher number in the same source
  /// link points at that next chapter ([ContinueEntry.isNext] is `true`, with
  /// no resume position). A read chapter with nothing after it resumes the
  /// same chapter. Chapters with no parsed number are never treated as next.
  Stream<List<ContinueEntry>> watchContinueReading({int limit = 20});
}
