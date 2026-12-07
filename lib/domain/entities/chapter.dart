/// One chapter of one title on one source.
///
/// Both [number] (sortable) and [numberDisplay] (the source's spelling) are
/// kept; deriving one from the other loses values like `12.5 Extra`
/// (`docs/DATABASE.md` A3.4).
final class Chapter {
  const Chapter({
    required this.id,
    required this.mangaSourceId,
    required this.sourceChapterKey,
    this.number,
    required this.numberDisplay,
    this.title,
    this.volume,
    this.lang,
    this.pageCount,
    this.publishedAt,
    required this.fetchedAt,
  });

  /// MORI id (UUIDv7 text), stable across source refreshes.
  final String id;

  final String mangaSourceId;

  /// The source's own chapter key.
  final String sourceChapterKey;

  /// Parsed number, or `null` when the source's label is not numeric.
  final double? number;

  /// The source's label: `12.5`, `Oneshot`, `Extra 1`.
  final String numberDisplay;

  final String? title;
  final String? volume;
  final String? lang;
  final int? pageCount;
  final DateTime? publishedAt;

  /// When this chapter was last fetched from the source.
  final DateTime fetchedAt;
}

/// What a source reports for a chapter, before MORI assigns an id.
///
/// Upserts match on [sourceChapterKey] and keep the existing row's id, so
/// `chapter_state` and `bookmarks` survive a refresh.
final class ChapterDraft {
  const ChapterDraft({
    required this.sourceChapterKey,
    required this.numberDisplay,
    this.number,
    this.title,
    this.volume,
    this.lang,
    this.pageCount,
    this.publishedAt,
  });

  final String sourceChapterKey;
  final String numberDisplay;
  final double? number;
  final String? title;
  final String? volume;
  final String? lang;
  final int? pageCount;
  final DateTime? publishedAt;
}
