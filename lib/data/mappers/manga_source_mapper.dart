import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/entities/manga_source.dart';
import '../../domain/enums/manga_source_status.dart';
import 'date_time_mapper.dart';

extension MangaSourceRowMapper on MangaSourceData {
  MangaSource toEntity() => MangaSource(
    id: id,
    mangaId: mangaId,
    sourceId: sourceId,
    sourceMangaKey: sourceMangaKey,
    sourceUrl: sourceUrl,
    sourceTitle: sourceTitle,
    latestChapterNumber: latestChapterNumber,
    chapterCount: chapterCount,
    status: MangaSourceStatus.parse(status),
    lastSyncedAt: lastSyncedAt == null
        ? null
        : dateTimeFromEpochMillis(lastSyncedAt!),
  );
}

extension MangaSourceEntityMapper on MangaSource {
  MangaSourcesCompanion toCompanion() => MangaSourcesCompanion(
    id: Value(id),
    mangaId: Value(mangaId),
    sourceId: Value(sourceId),
    sourceMangaKey: Value(sourceMangaKey),
    sourceUrl: Value(sourceUrl),
    sourceTitle: Value(sourceTitle),
    latestChapterNumber: Value(latestChapterNumber),
    chapterCount: Value(chapterCount),
    status: Value(status.storageValue),
    lastSyncedAt: Value(
      lastSyncedAt == null ? null : epochMillisFromDateTime(lastSyncedAt!),
    ),
  );
}
