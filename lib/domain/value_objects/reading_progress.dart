/// Reader position within a chapter: `(pageIndex, fraction)`.
///
/// The fraction is relative (0.0–1.0), never a pixel offset, so a restore
/// survives window resizes (`docs/DATABASE.md` A3.7). Both parts are optional:
/// a chapter can be opened without either, and history rows may carry only one.
final class ReadingProgress {
  /// An empty position: no page, no fraction.
  const ReadingProgress.none() : pageIndex = null, fraction = null;

  ReadingProgress({this.pageIndex, this.fraction}) {
    final page = pageIndex;
    if (page != null && page < 0) {
      throw ArgumentError.value(page, 'pageIndex', 'must be >= 0');
    }
    final value = fraction;
    if (value != null && (value.isNaN || value < 0 || value > 1)) {
      throw ArgumentError.value(value, 'fraction', 'must be between 0 and 1');
    }
  }

  /// Zero-based page index, or `null` when unknown.
  final int? pageIndex;

  /// Relative position within the chapter, or `null` when unknown.
  final double? fraction;

  /// Whether neither part is known.
  bool get isEmpty => pageIndex == null && fraction == null;

  @override
  bool operator ==(Object other) =>
      other is ReadingProgress &&
      other.pageIndex == pageIndex &&
      other.fraction == fraction;

  @override
  int get hashCode => Object.hash(pageIndex, fraction);

  @override
  String toString() =>
      'ReadingProgress(pageIndex: $pageIndex, fraction: $fraction)';
}
