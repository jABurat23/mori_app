import 'package:freezed_annotation/freezed_annotation.dart';

part 'remote_chapter.freezed.dart';

/// One chapter as a source reports it, before MORI assigns an id.
///
/// Mirrors `ChapterDraft` field for field under source-side names: [key] is
/// the source's chapter key (`sourceChapterKey` once persisted), and [name]
/// is the chapter's full source label before number parsing.
@freezed
abstract class RemoteChapter with _$RemoteChapter {
  const factory RemoteChapter({
    /// The source's own key for this chapter.
    required String key,

    /// The chapter's name as the source spells it (before parsing).
    required String name,

    /// Display label: `12.5`, `Oneshot`, `Extra 1`.
    required String numberDisplay,

    /// Parsed number, or `null` when the name carries no number.
    double? number,
    String? volume,
    String? title,
    String? lang,
    int? pageCount,
    DateTime? publishedAt,
  }) = _RemoteChapter;
}
