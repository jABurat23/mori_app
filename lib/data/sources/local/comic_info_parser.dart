import 'dart:convert';
import 'dart:typed_data';

import 'package:xml/xml.dart';

import '../../../core/logging/app_logger.dart';

/// The fields MORI reads from a `ComicInfo.xml` (`docs/SOURCES.md` §4.1).
///
/// Everything else in the file — including the Manga reading-direction flag —
/// is ignored; the flag is noted as a future reader setting, not data.
final class ComicInfoData {
  const ComicInfoData({
    this.series,
    this.title,
    this.summary,
    this.writer,
    this.penciller,
    this.genre,
    this.year,
    this.number,
    this.volume,
    this.languageISO,
  });

  final String? series;
  final String? title;
  final String? summary;
  final String? writer;
  final String? penciller;
  final String? genre;
  final int? year;
  final String? number;
  final String? volume;
  final String? languageISO;
}

/// Parses a `ComicInfo.xml` document, tolerantly.
///
/// Returns `null` — never throws — for malformed XML, undecodable bytes, or
/// input over the 1 MiB cap, so one bad file can never fail a scan.
ComicInfoData? parseComicInfoBytes(Uint8List bytes, {String? source}) {
  if (bytes.length > comicInfoMaxBytes) {
    AppLogger.log.warning(
      'Ignoring ComicInfo.xml over 1 MiB (${bytes.length} bytes)'
      '${source == null ? '' : ' in $source'}',
    );
    return null;
  }

  try {
    final document = XmlDocument.parse(utf8.decode(bytes));
    final root = _findComicInfoElement(document);
    if (root == null) {
      AppLogger.log.warning(
        'Ignoring ComicInfo.xml without a ComicInfo element'
        '${source == null ? '' : ' in $source'}',
      );
      return null;
    }
    return ComicInfoData(
      series: _childText(root, 'Series'),
      title: _childText(root, 'Title'),
      summary: _childText(root, 'Summary'),
      writer: _childText(root, 'Writer'),
      penciller: _childText(root, 'Penciller'),
      genre: _childText(root, 'Genre'),
      year: int.tryParse(_childText(root, 'Year') ?? ''),
      number: _childText(root, 'Number'),
      volume: _childText(root, 'Volume'),
      languageISO: _childText(root, 'LanguageISO'),
    );
  } catch (error, stackTrace) {
    AppLogger.log.warning(
      'Ignoring malformed ComicInfo.xml${source == null ? '' : ' in $source'}',
      error,
      stackTrace,
    );
    return null;
  }
}

/// Documents larger than this are ignored unread (1 MiB).
const int comicInfoMaxBytes = 1024 * 1024;

XmlElement? _findComicInfoElement(XmlDocument document) {
  final root = document.rootElement;
  if (root.localName == 'ComicInfo') {
    return root;
  }
  for (final element in document.descendants.whereType<XmlElement>()) {
    if (element.localName == 'ComicInfo') {
      return element;
    }
  }
  return null;
}

String? _childText(XmlElement parent, String tag) {
  for (final child in parent.children.whereType<XmlElement>()) {
    if (child.localName == tag) {
      final text = child.innerText.trim();
      return text.isEmpty ? null : text;
    }
  }
  return null;
}
