import '../enums/manga_source_status.dart';

/// One relationship between a canonical title and a source.
///
/// Chapters hang off this row, not off the title, because each source has its
/// own numbering and page list (`docs/DATABASE.md` A3.3).
final class MangaSource {
  const MangaSource({
    required this.id,
    required this.mangaId,
    required this.sourceId,
    required this.sourceMangaKey,
    this.sourceUrl,
    this.sourceTitle,
    this.latestChapterNumber,
    this.chapterCount,
    this.status = MangaSourceStatus.ok,
    this.lastSyncedAt,
  });

  /// MORI id (UUIDv7 text).
  final String id;

  final String mangaId;
  final String sourceId;

  /// The source's own key for this series.
  final String sourceMangaKey;

  final String? sourceUrl;

  /// Title as the source spells it.
  final String? sourceTitle;

  final double? latestChapterNumber;
  final int? chapterCount;
  final MangaSourceStatus status;
  final DateTime? lastSyncedAt;
}
