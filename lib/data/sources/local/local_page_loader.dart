import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../../../domain/repositories/settings_repository.dart';
import 'local_archive.dart';
import 'local_exceptions.dart';

/// Builds the `file:` page URL for a loose image at [absolutePath].
String localFilePageUrl(String absolutePath) =>
    Uri.file(absolutePath).toString();

/// Builds the `mori-archive:` page URL for one archive [entryName].
///
/// Format: `mori-archive:<percent-encoded absolute archive path>!/<percent-encoded entry name>`
/// (`docs/SOURCES.md` §4.1). Percent-encoding both sides means a literal `!`
/// or `/` inside either part can never be mistaken for the separator.
String localArchivePageUrl(String archivePath, String entryName) =>
    'mori-archive:${Uri.encodeComponent(archivePath)}'
    '!/${Uri.encodeComponent(entryName)}';

/// Loads page bytes for the two local URL schemes.
///
/// Security rule: the resolved file or archive must be inside the configured
/// local root. `..` tricks, other drives, and symlink escapes are rejected
/// with [LocalPageAccessException] after `resolveSymbolicLinks` — lexical
/// checks alone would miss a junction pointing out of the root. One page is
/// capped at [maxPageBytes] ([LocalPageTooLargeException]) and archive entry
/// sizes are checked against the central directory before decompression.
final class LocalPageLoader {
  LocalPageLoader({required SettingsRepository settingsRepository})
    : _settings = settingsRepository;

  /// Hard cap for one page: 64 MiB.
  static const int maxPageBytes = 64 * 1024 * 1024;

  final SettingsRepository _settings;

  /// Loads the page at [pageUrl] (`file:` or `mori-archive:`).
  Future<Uint8List> load(String pageUrl) async {
    final root = (await _settings.get(settingsKeyLocalRoot))?.trim();
    if (root == null || root.isEmpty) {
      throw LocalPageAccessException(pageUrl, 'no local root is configured');
    }
    final resolvedRoot = await _resolvePath(root);

    if (pageUrl.startsWith('file:')) {
      return _loadLoose(pageUrl, resolvedRoot);
    }
    if (pageUrl.startsWith('mori-archive:')) {
      return _loadFromArchive(pageUrl, resolvedRoot);
    }
    throw LocalPageAccessException(pageUrl, 'unsupported page URL scheme');
  }

  Future<Uint8List> _loadLoose(String pageUrl, String resolvedRoot) async {
    final String path;
    try {
      path = Uri.parse(pageUrl).toFilePath();
    } on FormatException {
      throw LocalPageAccessException(pageUrl, 'malformed file URI');
    }
    if (!p.isAbsolute(path)) {
      throw LocalPageAccessException(pageUrl, 'file URI is not absolute');
    }

    final resolved = await _resolvePath(path);
    _requireInside(pageUrl, resolvedRoot, resolved);

    final file = File(resolved);
    final size = await file.length();
    if (size > maxPageBytes) {
      throw LocalPageTooLargeException(size, maxPageBytes);
    }
    final bytes = await file.readAsBytes();
    if (bytes.length > maxPageBytes) {
      throw LocalPageTooLargeException(bytes.length, maxPageBytes);
    }
    return bytes;
  }

  Future<Uint8List> _loadFromArchive(
    String pageUrl,
    String resolvedRoot,
  ) async {
    final rest = pageUrl.substring('mori-archive:'.length);
    final separator = rest.indexOf('!/');
    if (separator < 0) {
      throw LocalPageAccessException(pageUrl, 'missing entry separator');
    }
    final String archivePath;
    final String entryName;
    try {
      archivePath = Uri.decodeComponent(rest.substring(0, separator));
      entryName = Uri.decodeComponent(rest.substring(separator + 2));
    } on FormatException {
      throw LocalPageAccessException(pageUrl, 'malformed archive page URL');
    }
    if (!p.isAbsolute(archivePath)) {
      throw LocalPageAccessException(pageUrl, 'archive path is not absolute');
    }
    final normalizedEntry = LocalArchive.normalize(entryName);
    if (normalizedEntry.split('/').contains('..')) {
      throw LocalPageAccessException(pageUrl, 'entry name escapes the archive');
    }

    final resolvedArchive = await _resolvePath(archivePath);
    _requireInside(pageUrl, resolvedRoot, resolvedArchive);

    final handle = LocalArchive.open(resolvedArchive);
    try {
      for (final entry in handle.archive.files) {
        if (LocalArchive.normalize(entry.name) != normalizedEntry) {
          continue;
        }
        if (entry.size > maxPageBytes) {
          throw LocalPageTooLargeException(entry.size, maxPageBytes);
        }
        final bytes = entry.readBytes();
        if (bytes == null) {
          throw LocalPageAccessException(
            pageUrl,
            'entry could not be decompressed',
          );
        }
        if (bytes.length > maxPageBytes) {
          throw LocalPageTooLargeException(bytes.length, maxPageBytes);
        }
        return bytes;
      }
    } finally {
      handle.close();
    }
    throw LocalPageAccessException(pageUrl, 'entry not found in archive');
  }

  /// Resolves `.`/`..` and symlinks, returning a normalised absolute path.
  ///
  /// For a path whose tail does not exist yet, `resolveSymbolicLinks`
  /// resolves the existing prefix and appends the rest, which still lands
  /// outside the root when the logical path escapes it.
  Future<String> _resolvePath(String path) async {
    final absolute = p.normalize(p.absolute(path));
    try {
      final entity =
          FileSystemEntity.typeSync(absolute) == FileSystemEntityType.directory
          ? Directory(absolute)
          : File(absolute);
      return p.normalize(await entity.resolveSymbolicLinks());
    } on FileSystemException {
      return absolute;
    }
  }

  void _requireInside(String pageUrl, String resolvedRoot, String resolved) {
    if (!_isWithin(resolvedRoot, resolved)) {
      throw LocalPageAccessException(
        pageUrl,
        'resolves outside the local root',
      );
    }
  }

  /// Whether [candidate] is strictly inside [root] (both already resolved).
  static bool _isWithin(String root, String candidate) {
    final compareRoot = Platform.isWindows ? root.toLowerCase() : root;
    final compareCandidate = Platform.isWindows
        ? candidate.toLowerCase()
        : candidate;
    if (compareCandidate == compareRoot) {
      return false;
    }
    final relative = p.relative(compareCandidate, from: compareRoot);
    final parts = p.split(relative);
    return parts.isNotEmpty && parts.first != '..';
  }
}
