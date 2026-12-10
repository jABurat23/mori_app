import 'package:freezed_annotation/freezed_annotation.dart';

import '../entities/bookmark.dart';

part 'bookmark_with_context.freezed.dart';

/// A bookmark joined with the display data its card needs.
///
/// `mangaId` and `mangaSourceId` come from `chapters` → `manga_sources`; the
/// chapter label is the source's own spelling (`numberDisplay`), not a parsed
/// number.
@freezed
abstract class BookmarkWithContext with _$BookmarkWithContext {
  const factory BookmarkWithContext({
    required Bookmark bookmark,
    required String mangaId,
    required String mangaSourceId,
    required String chapterNumberDisplay,
    String? chapterTitle,
  }) = _BookmarkWithContext;
}
