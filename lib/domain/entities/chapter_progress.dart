import 'package:freezed_annotation/freezed_annotation.dart';

import '../value_objects/reading_progress.dart';

part 'chapter_progress.freezed.dart';

/// Progress and read state for one chapter (`docs/DATABASE.md` A3.7).
///
/// Absence of this row means unread. [isRead] is binary; there is no separate
/// "completed" flag in the schema.
@freezed
abstract class ChapterProgress with _$ChapterProgress {
  const factory ChapterProgress({
    required String chapterId,
    required bool isRead,
    required ReadingProgress progress,
    required DateTime updatedAt,
  }) = _ChapterProgress;
}
