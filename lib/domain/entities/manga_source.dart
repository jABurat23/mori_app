import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums/manga_source_status.dart';

part 'manga_source.freezed.dart';

/// One relationship between a canonical title and a source.
///
/// Chapters hang off this row, not off the title, because each source has its
/// own numbering and page list (`docs/DATABASE.md` A3.3).
@freezed
abstract class MangaSource with _$MangaSource {
  const factory MangaSource({
    /// MORI id (UUIDv7 text).
    required String id,
    required String mangaId,
    required String sourceId,

    /// The source's own key for this series.
    required String sourceMangaKey,
    String? sourceUrl,

    /// Title as the source spells it.
    String? sourceTitle,
    double? latestChapterNumber,
    int? chapterCount,
    @Default(MangaSourceStatus.ok) MangaSourceStatus status,
    DateTime? lastSyncedAt,
  }) = _MangaSource;
}
