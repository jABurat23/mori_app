import 'package:drift/drift.dart';

import '../tables/chapter_state.dart';
import '../tables/chapters.dart';
import '../tables/manga_sources.dart';

/// History is a view, not a table (`docs/DATABASE.md` §3.8).
///
/// Columns: chapter_id, manga_source_id, manga_id, last_page_index,
/// progress_fraction, is_read, read_at (alias for chapter_state.updated_at).
///
/// Order by `read_at DESC` for the History screen.
abstract class ReadingHistory extends View {
  ChapterState get chapterState;

  Chapters get chapters;

  MangaSources get mangaSources;

  /// `read_at` is the view's real column name for `chapter_state.updated_at`.
  /// Declaring it as a named expression keeps the generated data class field
  /// in sync with the SQL column, instead of leaking `updated_at` through.
  Expression<int> get readAt => chapterState.updatedAt;

  @override
  Query<HasResultSet, dynamic> as() =>
      select([
        chapterState.chapterId,
        chapters.mangaSourceId,
        mangaSources.mangaId,
        chapterState.lastPageIndex,
        chapterState.progressFraction,
        chapterState.isRead,
        readAt,
      ]).from(chapterState).join([
        innerJoin(chapters, chapters.id.equalsExp(chapterState.chapterId)),
        innerJoin(
          mangaSources,
          mangaSources.id.equalsExp(chapters.mangaSourceId),
        ),
      ]);
}
