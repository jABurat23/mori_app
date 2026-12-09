import 'package:freezed_annotation/freezed_annotation.dart';

part 'reader_page.freezed.dart';

/// One resolved page of a chapter.
///
/// This is the only page type the reader consumes: the reader never imports a
/// source (invariant #1 in `AGENTS.md`). [url] may be time-limited; when it
/// expires the repository re-resolves pages and the reader swaps to the new
/// list.
@freezed
abstract class ReaderPage with _$ReaderPage {
  const factory ReaderPage({
    required String chapterId,

    /// Zero-based position in the chapter.
    required int pageIndex,
    required String url,

    /// Request headers the source requires (for example `Referer`).
    @Default(<String, String>{}) Map<String, String> headers,
    int? width,
    int? height,
    int? byteSize,
    DateTime? fetchedAt,
  }) = _ReaderPage;
}
