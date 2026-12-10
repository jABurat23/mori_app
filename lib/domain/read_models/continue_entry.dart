import 'package:freezed_annotation/freezed_annotation.dart';

part 'continue_entry.freezed.dart';

/// One resume target per library title for the Continue Reading shelf.
///
/// [isNext] is `true` when the title's most recently touched chapter is read
/// and a later chapter exists in the same source link: the card offers that
/// next chapter and carries no saved position ([resumePageIndex] and
/// [progressFraction] are `null`). When the touched chapter is unread, or it is
/// the last one, the same chapter is resumed with its stored position.
@freezed
abstract class ContinueEntry with _$ContinueEntry {
  const factory ContinueEntry({
    required String mangaId,
    required String mangaTitle,
    String? coverPath,
    required String chapterId,
    required String mangaSourceId,
    required String chapterNumberDisplay,
    int? resumePageIndex,
    double? progressFraction,
    required bool isNext,

    /// When the title was last touched, used to order the shelf.
    required DateTime readAt,
  }) = _ContinueEntry;
}
