import 'package:freezed_annotation/freezed_annotation.dart';

part 'bookmark.freezed.dart';

/// A saved page inside one chapter (`docs/DATABASE.md` §3.9).
///
/// The title is not stored: it is derived by joining `chapters` →
/// `manga_sources`, so a bookmark cannot disagree with the link it belongs to.
/// `(chapterId, pageIndex)` is unique by repository rule, not by the schema
/// (there is no unique index), so every write goes through
/// `BookmarkRepository.add`.
@freezed
abstract class Bookmark with _$Bookmark {
  const factory Bookmark({
    /// MORI id (UUIDv7 text).
    required String id,
    required String chapterId,

    /// Zero-based position in the chapter.
    required int pageIndex,
    String? note,

    /// Optional local thumbnail.
    String? thumbnailPath,
    required DateTime createdAt,
  }) = _Bookmark;
}
