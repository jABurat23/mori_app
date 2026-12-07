import '../value_objects/reading_progress.dart';

/// Progress and read state for one chapter (`docs/DATABASE.md` A3.7).
///
/// Absence of this row means unread. [isRead] is binary; there is no separate
/// "completed" flag in the schema.
final class ChapterProgress {
  const ChapterProgress({
    required this.chapterId,
    required this.isRead,
    required this.progress,
    required this.updatedAt,
  });

  final String chapterId;
  final bool isRead;
  final ReadingProgress progress;
  final DateTime updatedAt;
}
