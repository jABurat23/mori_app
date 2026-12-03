import 'package:drift/drift.dart';

import '../tables/chapter_state.dart';
import '../tables/chapters.dart';
import '../tables/manga_sources.dart';

/// History is a view, not a table (`docs/DATABASE.md` §3.8).
///
/// Order by `read_at DESC` for the History screen.
abstract class ReadingHistory extends View {
  ChapterState get chapterState;

  Chapters get chapters;

  MangaSources get mangaSources;

  @override
  Query<HasResultSet, dynamic> as() => select([
        chapterState.chapterId,
        chapters.mangaSourceId,
        mangaSources.mangaId,
        chapterState.lastPageIndex,
        chapterState.progressFraction,
        chapterState.isCompleted,
        chapterState.updatedAt,
      ]).from(chapterState).join([
        innerJoin(
          chapters,
          chapters.id.equalsExp(chapterState.chapterId),
        ),
        innerJoin(
          mangaSources,
          mangaSources.id.equalsExp(chapters.mangaSourceId),
        ),
      ]);
}
