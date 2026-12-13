import 'package:path/path.dart' as p;

/// Layout constants and name rules for the Local Files source
/// (`docs/SOURCES.md` §4.1 as implemented).
///
/// A series is an immediate subdirectory of the configured root. A chapter is
/// a `.cbz`/`.zip` file anywhere under the series folder (volume folders are
/// walked through) or a subdirectory that directly contains image files.
abstract final class LocalLayout {
  /// Source id stored on `manga_sources.source_id`.
  static const String sourceId = 'local';

  /// Image extensions a chapter may contain (lowercase, no dot).
  static const Set<String> imageExtensions = <String>{
    'jpg',
    'jpeg',
    'png',
    'webp',
    'gif',
    'bmp',
  };

  /// Archive extensions treated as chapters (lowercase, no dot).
  static const Set<String> archiveExtensions = <String>{'cbz', 'zip'};

  /// Cover file stems, in priority order, matched case-insensitively in the
  /// series folder root.
  static const List<String> coverStems = <String>[
    'cover.jpg',
    'cover.jpeg',
    'cover.png',
    'cover.webp',
  ];

  /// Folder names that are never series or chapters, on any platform.
  static const Set<String> skippedFolderNames = <String>{
    r'$RECYCLE.BIN',
    'System Volume Information',
    '@eaDir',
  };

  /// File names filtered out of page lists (compared case-insensitively).
  static const Set<String> junkFileNames = <String>{'thumbs.db', '.ds_store'};

  /// Path segment that marks macOS resource-fork folders in archives.
  static const String macosxSegment = '__MACOSX';

  /// Extensions of archived chapters, for `parseChapterName` display names.
  static String extensionOf(String fileName) {
    final dot = fileName.lastIndexOf('.');
    if (dot < 0 || dot == fileName.length - 1) {
      return '';
    }
    return fileName.substring(dot + 1).toLowerCase();
  }

  static bool isImageName(String fileName) =>
      imageExtensions.contains(extensionOf(fileName));

  static bool isArchiveName(String fileName) =>
      archiveExtensions.contains(extensionOf(fileName));

  /// Hidden names (starting with `.`) and OS system folders are skipped at
  /// every level.
  static bool isSkippedFolderName(String name) =>
      name.startsWith('.') || skippedFolderNames.contains(name);

  /// A single path segment that page lists must ignore wherever it appears.
  static bool isIgnoredSegment(String segment) =>
      segment.startsWith('.') ||
      segment == macosxSegment ||
      junkFileNames.contains(segment.toLowerCase());

  /// Normalises an archive entry name to `/` separators.
  static String normalizeEntryName(String entryName) =>
      entryName.replaceAll('\\', '/');

  /// Splits a `/`-separated relative path.
  static List<String> segmentsOf(String relativePath) =>
      relativePath.split('/').where((s) => s.isNotEmpty).toList();

  /// Relative path of [child] under [parent] with `/` separators — the form
  /// stored as a chapter key.
  static String relativeKey(String parent, String child) =>
      p.relative(child, from: parent).replaceAll('\\', '/');
}
