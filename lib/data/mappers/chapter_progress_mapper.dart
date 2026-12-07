import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/entities/chapter_progress.dart';
import '../../domain/value_objects/reading_progress.dart';
import 'date_time_mapper.dart';

extension ChapterProgressRowMapper on ChapterStateData {
  ChapterProgress toEntity() => ChapterProgress(
    chapterId: chapterId,
    isRead: isRead,
    progress: ReadingProgress(
      pageIndex: lastPageIndex,
      fraction: progressFraction,
    ),
    updatedAt: dateTimeFromEpochMillis(updatedAt),
  );
}

extension ChapterProgressEntityMapper on ChapterProgress {
  ChapterStateCompanion toCompanion() => ChapterStateCompanion(
    chapterId: Value(chapterId),
    isRead: Value(isRead),
    lastPageIndex: Value(progress.pageIndex),
    progressFraction: Value(progress.fraction),
    updatedAt: Value(epochMillisFromDateTime(updatedAt)),
  );
}
