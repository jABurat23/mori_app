import 'package:freezed_annotation/freezed_annotation.dart';

part 'library_card_stats.freezed.dart';

/// Per-title chapter counts for a library card.
///
/// Counts come from the title's **primary link** only — the link with the most
/// chapters, ties broken by the smallest link id (`docs/DATABASE.md` §3.13).
/// Aggregating across a title's sources is a future design, not a sum: two
/// sources often carry overlapping chapters, and counting both would invent
/// chapters the reader never sees.
@freezed
abstract class LibraryCardStats with _$LibraryCardStats {
  const factory LibraryCardStats({
    required String mangaId,
    required int totalChapters,
    required int readChapters,
  }) = _LibraryCardStats;

  const LibraryCardStats._();

  /// Chapters on the primary link that are not marked read.
  int get unreadChapters => totalChapters - readChapters;

  /// 0.0 when the title has no chapters, so a cover bar never divides by zero.
  double get fractionRead =>
      totalChapters == 0 ? 0.0 : readChapters / totalChapters;
}
