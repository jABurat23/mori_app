import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;

/// A real temporary local-library root with real CBZ files, for adapter,
/// scanner, service and page-loader tests.
///
/// Everything is built with the `archive` package's encoder and a tiny valid
/// PNG, exactly like a user's folder would look on disk.
final class LocalFixture {
  LocalFixture._(this.root);

  /// The temporary root directory (the folder MORI is configured to read).
  final Directory root;

  /// 1x1 transparent PNG — the smallest decodable image.
  static final Uint8List tinyPng = Uint8List.fromList(<int>[
    137,
    80,
    78,
    71,
    13,
    10,
    26,
    10,
    0,
    0,
    0,
    13,
    73,
    72,
    68,
    82,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    1,
    8,
    6,
    0,
    0,
    0,
    31,
    21,
    196,
    137,
    0,
    0,
    0,
    10,
    73,
    68,
    65,
    84,
    120,
    156,
    99,
    0,
    1,
    0,
    0,
    5,
    0,
    1,
    13,
    10,
    45,
    180,
    0,
    0,
    0,
    0,
    73,
    69,
    78,
    68,
    174,
    66,
    96,
    130,
  ]);

  static Future<LocalFixture> create() async {
    final root = await Directory.systemTemp.createTemp('mori_local_test_');
    return LocalFixture._(root);
  }

  /// Absolute path of [relative] (with `/` or platform separators) under the
  /// fixture root.
  String path(String relative) =>
      p.joinAll(<String>[root.path, ...relative.split('/')]);

  Future<Directory> seriesDir(String name) async {
    final dir = Directory(path(name));
    await dir.create(recursive: true);
    return dir;
  }

  /// Writes [bytes] at root-relative [relativePath], creating parents.
  Future<File> writeFile(String relativePath, List<int> bytes) async {
    final file = File(path(relativePath));
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  Future<File> writeText(String relativePath, String text) =>
      writeFile(relativePath, text.codeUnits);

  /// Creates a real `.cbz`/`.zip` chapter at `<series>/<fileName>` from
  /// [entries] (name -> bytes). A `null` byte value writes the tiny PNG.
  Future<File> addArchiveChapter(
    String series,
    String fileName,
    Map<String, List<int>?> entries,
  ) async {
    final archive = Archive();
    for (final entry in entries.entries) {
      archive.add(ArchiveFile.bytes(entry.key, entry.value ?? tinyPng));
    }
    final bytes = ZipEncoder().encode(archive);
    return writeFile('$series/$fileName', bytes);
  }

  /// Creates an image-folder chapter `<series>/<chapterFolder>` holding
  /// [pageNames] (each the tiny PNG), creating nested names as needed.
  Future<Directory> addLooseChapter(
    String series,
    String chapterFolder,
    List<String> pageNames,
  ) async {
    for (final page in pageNames) {
      await writeFile('$series/$chapterFolder/$page', tinyPng);
    }
    return Directory(path('$series/$chapterFolder'));
  }

  /// Drops a cover file into a series folder.
  Future<File> addCover(String series, String fileName, [List<int>? bytes]) =>
      writeFile('$series/$fileName', bytes ?? tinyPng);

  /// Writes a series-level `ComicInfo.xml`.
  Future<File> writeSeriesComicInfo(String series, String xml) =>
      writeText('$series/ComicInfo.xml', xml);

  /// Creates a corrupt "archive" (bytes that are not a zip at all).
  Future<File> addCorruptArchive(String series, String fileName) =>
      writeText('$series/$fileName', 'this is not a zip archive at all');

  /// Removes the whole fixture tree.
  Future<void> dispose() async {
    if (await root.exists()) {
      await root.delete(recursive: true);
    }
  }
}
