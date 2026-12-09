import 'package:freezed_annotation/freezed_annotation.dart';

part 'chapter.freezed.dart';

/// One chapter of one title on one source.
///
/// Both [number] (sortable) and [numberDisplay] (the source's spelling) are
/// kept; deriving one from the other loses values like `12.5 Extra`
/// (`docs/DATABASE.md` A3.4).
@freezed
abstract class Chapter with _$Chapter {
  const factory Chapter({
    /// MORI id (UUIDv7 text), stable across source refreshes.
    required String id,
    required String mangaSourceId,

    /// The source's own chapter key.
    required String sourceChapterKey,

    /// Parsed number, or `null` when the source's label is not numeric.
    double? number,

    /// The source's label: `12.5`, `Oneshot`, `Extra 1`.
    required String numberDisplay,
    String? title,
    String? volume,
    String? lang,
    int? pageCount,
    DateTime? publishedAt,

    /// When this chapter was last fetched from the source.
    required DateTime fetchedAt,
  }) = _Chapter;
}

/// What a source reports for a chapter, before MORI assigns an id.
///
/// Upserts match on [sourceChapterKey] and keep the existing row's id, so
/// `chapter_state` and `bookmarks` survive a refresh.
@freezed
abstract class ChapterDraft with _$ChapterDraft {
  const factory ChapterDraft({
    required String sourceChapterKey,
    required String numberDisplay,
    double? number,
    String? title,
    String? volume,
    String? lang,
    int? pageCount,
    DateTime? publishedAt,
  }) = _ChapterDraft;
}
