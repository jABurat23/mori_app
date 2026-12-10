import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/entities/bookmark.dart';
import 'date_time_mapper.dart';

extension BookmarkRowMapper on BookmarkData {
  Bookmark toEntity() => Bookmark(
    id: id,
    chapterId: chapterId,
    pageIndex: pageIndex,
    note: note,
    thumbnailPath: thumbnailPath,
    createdAt: dateTimeFromEpochMillis(createdAt),
  );
}

extension BookmarkEntityMapper on Bookmark {
  BookmarksCompanion toCompanion() => BookmarksCompanion(
    id: Value(id),
    chapterId: Value(chapterId),
    pageIndex: Value(pageIndex),
    note: Value(note),
    thumbnailPath: Value(thumbnailPath),
    createdAt: Value(epochMillisFromDateTime(createdAt)),
  );
}
