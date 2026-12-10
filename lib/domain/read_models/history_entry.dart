import 'package:freezed_annotation/freezed_annotation.dart';

part 'history_entry.freezed.dart';

/// One chapter the user has touched, with the display data for a history row.
///
/// History is the `reading_history` view (`docs/DATABASE.md` §3.8): it is
/// derived from `chapter_state`, never written directly. There is no
/// clear-history operation because deleting these rows would also erase read
/// marks; see `HistoryRepository`.
@freezed
abstract class HistoryEntry with _$HistoryEntry {
  const factory HistoryEntry({
    required String chapterId,
    required String mangaSourceId,
    required String mangaId,
    required String mangaTitle,
    String? coverPath,
    required String chapterNumberDisplay,
    String? chapterTitle,
    int? lastPageIndex,
    double? progressFraction,
    required bool isRead,

    /// `chapter_state.updated_at` exposed by the view as `read_at`.
    required DateTime readAt,
  }) = _HistoryEntry;
}
