import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/entities/chapter.dart';
import 'date_time_mapper.dart';

extension ChapterRowMapper on ChapterData {
  Chapter toEntity() => Chapter(
    id: id,
    mangaSourceId: mangaSourceId,
    sourceChapterKey: sourceChapterKey,
    number: number,
    numberDisplay: numberDisplay,
    title: title,
    volume: volume,
    lang: lang,
    pageCount: pageCount,
    publishedAt: publishedAt == null
        ? null
        : dateTimeFromEpochMillis(publishedAt!),
    fetchedAt: dateTimeFromEpochMillis(fetchedAt),
  );
}

extension ChapterEntityMapper on Chapter {
  ChaptersCompanion toCompanion() => ChaptersCompanion(
    id: Value(id),
    mangaSourceId: Value(mangaSourceId),
    sourceChapterKey: Value(sourceChapterKey),
    number: Value(number),
    numberDisplay: Value(numberDisplay),
    title: Value(title),
    volume: Value(volume),
    lang: Value(lang),
    pageCount: Value(pageCount),
    publishedAt: Value(
      publishedAt == null ? null : epochMillisFromDateTime(publishedAt!),
    ),
    fetchedAt: Value(epochMillisFromDateTime(fetchedAt)),
  );
}
