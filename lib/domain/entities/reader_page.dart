/// One resolved page of a chapter.
///
/// This is the only page type the reader consumes: the reader never imports a
/// source (invariant #1 in `AGENTS.md`). [url] may be time-limited; when it
/// expires the repository re-resolves pages and the reader swaps to the new
/// list.
final class ReaderPage {
  const ReaderPage({
    required this.chapterId,
    required this.pageIndex,
    required this.url,
    this.headers = const <String, String>{},
    this.width,
    this.height,
    this.byteSize,
    this.fetchedAt,
  });

  final String chapterId;

  /// Zero-based position in the chapter.
  final int pageIndex;

  final String url;

  /// Request headers the source requires (for example `Referer`).
  final Map<String, String> headers;

  final int? width;
  final int? height;
  final int? byteSize;
  final DateTime? fetchedAt;
}
