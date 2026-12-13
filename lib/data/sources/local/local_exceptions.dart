/// The configured local root is unset, missing, unreadable, or not a folder.
///
/// Thrown before anything is written: a caller that sees this knows the
/// library was left exactly as it was.
final class LocalRootUnavailableException implements Exception {
  const LocalRootUnavailableException({this.rootPath, this.message});

  /// The offending root path, when one was configured.
  final String? rootPath;

  /// Human-readable detail for logs.
  final String? message;

  @override
  String toString() =>
      'LocalRootUnavailableException(rootPath: $rootPath, message: $message)';
}

/// A series key that has no folder under the local root.
final class LocalSeriesNotFoundException implements Exception {
  const LocalSeriesNotFoundException(this.seriesKey);

  final String seriesKey;

  @override
  String toString() => 'LocalSeriesNotFoundException(seriesKey: $seriesKey)';
}

/// A chapter key that has no entry inside its (existing) series folder.
final class LocalChapterNotFoundException implements Exception {
  const LocalChapterNotFoundException(this.seriesKey, this.chapterKey);

  final String seriesKey;
  final String chapterKey;

  @override
  String toString() =>
      'LocalChapterNotFoundException(seriesKey: $seriesKey, '
      'chapterKey: $chapterKey)';
}

/// A page URL that resolves outside the configured local root (including
/// `..` traversal, another drive, or a symlink escape), or that matches no
/// entry of its archive.
final class LocalPageAccessException implements Exception {
  const LocalPageAccessException(this.path, [this.reason]);

  /// The offending page URL or resolved path.
  final String path;

  /// Human-readable detail for logs.
  final String? reason;

  @override
  String toString() => 'LocalPageAccessException(path: $path, reason: $reason)';
}

/// One page is larger than the loader will decompress or read into memory.
final class LocalPageTooLargeException implements Exception {
  const LocalPageTooLargeException(this.sizeBytes, this.capBytes);

  /// The page's size in bytes.
  final int sizeBytes;

  /// The configured cap in bytes.
  final int capBytes;

  @override
  String toString() =>
      'LocalPageTooLargeException(sizeBytes: $sizeBytes, '
      'capBytes: $capBytes)';
}
