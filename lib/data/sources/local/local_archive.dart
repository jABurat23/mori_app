import 'dart:typed_data';

import 'package:archive/archive_io.dart';

/// Random-access reading of chapter archives (`.cbz`/`.zip`).
///
/// Uses the `archive` package's file-backed API: [InputFileStream] seeks
/// inside the archive file (buffered chunks only, never the whole archive in
/// memory) and [ZipDecoder.decodeStream] reads only the end-of-central-
/// directory plus central directory. Listing therefore costs O(central
/// directory), and one entry decompresses on demand via
/// `ArchiveFile.readBytes`.
///
/// Handles must be closed: `ArchiveFile`s read lazily from the stream, and
/// an unclosed handle keeps the file locked (not just on Windows).
abstract final class LocalArchive {
  /// Opens [archivePath] and reads its central directory.
  ///
  /// `verify: true` makes a corrupt archive throw [ArchiveException]
  /// instead of silently yielding an empty listing. The caller owns the
  /// returned handle and must [ZipArchiveHandle.close] it.
  static ZipArchiveHandle open(String archivePath) {
    final stream = InputFileStream(archivePath);
    try {
      final archive = ZipDecoder().decodeStream(stream, verify: true);
      return ZipArchiveHandle._(stream, archive);
    } catch (_) {
      stream.closeSync();
      rethrow;
    }
  }

  /// Normalised entry names and uncompressed sizes, stream closed on return.
  static List<({String name, int size})> listEntryInfos(String archivePath) {
    final handle = open(archivePath);
    try {
      return <({String name, int size})>[
        for (final file in handle.archive.files)
          (name: normalize(file.name), size: file.size),
      ];
    } finally {
      handle.close();
    }
  }

  /// Bytes of the first entry whose normalised name satisfies [matches],
  /// or `null` when no entry matches. The stream is closed on return.
  static Uint8List? readFirstEntry(
    String archivePath,
    bool Function(String normalizedName) matches,
  ) {
    final handle = open(archivePath);
    try {
      for (final file in handle.archive.files) {
        if (matches(normalize(file.name))) {
          return file.readBytes();
        }
      }
      return null;
    } finally {
      handle.close();
    }
  }

  /// Entry names with `/` separators (the archive package may surface the
  /// `\` some Windows writers emit).
  static String normalize(String entryName) => entryName.replaceAll('\\', '/');
}

/// An open archive: central directory read, entries still lazy.
final class ZipArchiveHandle {
  ZipArchiveHandle._(this._stream, this.archive);

  final InputFileStream _stream;

  /// The decoded central directory (no entry content decompressed yet).
  final Archive archive;

  /// Releases the underlying file handle.
  void close() => _stream.closeSync();
}

/// Whether an archive entry name (already `/`-normalised) survives the page
/// filters in `local_layout.dart`: image file, no hidden or `__MACOSX`
/// segment, no directory entry.
bool isPageEntryName(String normalizedName) {
  if (normalizedName.isEmpty || normalizedName.endsWith('/')) {
    return false;
  }
  final segments = normalizedName.split('/');
  for (final segment in segments) {
    if (segment.isEmpty ||
        segment.startsWith('.') ||
        segment == '__MACOSX' ||
        segment.toLowerCase() == 'thumbs.db' ||
        segment.toLowerCase() == '.ds_store') {
      return false;
    }
  }
  return _hasImageExtension(segments.last);
}

bool _hasImageExtension(String fileName) {
  final dot = fileName.lastIndexOf('.');
  if (dot < 0 || dot == fileName.length - 1) {
    return false;
  }
  const extensions = <String>{'jpg', 'jpeg', 'png', 'webp', 'gif', 'bmp'};
  return extensions.contains(fileName.substring(dot + 1).toLowerCase());
}
