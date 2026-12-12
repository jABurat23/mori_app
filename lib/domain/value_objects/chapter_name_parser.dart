/// The parsed pieces of a chapter folder/file name.
///
/// Kept beside `number`/`numberDisplay` on `Chapter` (`docs/DATABASE.md`
/// §3.4): the number sorts, the display is what the source spelled, and the
/// title/volume ride along for the chapter list.
final class ParsedChapterName {
  const ParsedChapterName({
    this.number,
    required this.numberDisplay,
    this.volume,
    this.title,
  });

  /// Parsed chapter number, or `null` when the name carries no number
  /// (`Oneshot`, `Extra 1`, ...).
  final double? number;

  /// Display label, e.g. `12.5`, `Oneshot`, `Extra 1`.
  final String numberDisplay;

  /// Volume label with leading zeros removed (`03` -> `3`), when present.
  final String? volume;

  /// Trailing title after the chapter number (`The Return` in
  /// `Chapter 12.5 - The Return`), when present.
  final String? title;

  @override
  String toString() =>
      'ParsedChapterName(number: $number, numberDisplay: $numberDisplay, '
      'volume: $volume, title: $title)';
}

/// Formats a parsed chapter number for display: `12.0` -> `12`, `12.5` ->
/// `12.5`.
String formatChapterNumber(double number) {
  if (number == number.truncateToDouble()) {
    return number.toInt().toString();
  }
  var text = number.toString();
  if (text.contains('.')) {
    text = text.replaceAll(RegExp(r'0+$'), '');
    if (text.endsWith('.')) {
      text = text.substring(0, text.length - 1);
    }
  }
  return text;
}

/// Parses a chapter [name] (a folder or archive file name, with or without
/// its extension) into number, display, volume and title.
///
/// A leading `<seriesName> - ` prefix is stripped when [seriesName] is
/// given, bracketed tags such as `(Digital)` are ignored, and `Oneshot` /
/// `One-shot` both canonicalise to display `Oneshot` with no number.
/// Table-driven cases live in
/// `test/domain/value_objects/chapter_name_parser_test.dart`.
ParsedChapterName parseChapterName(String name, {String? seriesName}) {
  var clean = _stripExtension(name.trim());
  clean = _stripSeriesPrefix(clean, seriesName);
  clean = _stripBracketedTags(clean).trim();
  clean = clean.replaceAll(RegExp(r'\s+'), ' ').trim();

  if (clean.toLowerCase().replaceAll(RegExp(r'[\s\-_]'), '') == 'oneshot') {
    return const ParsedChapterName(numberDisplay: 'Oneshot');
  }

  for (final pattern in _numberedPatterns) {
    final match = pattern.regex.firstMatch(clean);
    if (match == null) {
      continue;
    }
    final number = double.tryParse(match.group(pattern.numberGroup)!);
    if (number == null) {
      continue;
    }
    final volumeText = pattern.volumeGroup == null
        ? null
        : match.group(pattern.volumeGroup!);
    return ParsedChapterName(
      number: number,
      numberDisplay: formatChapterNumber(number),
      volume: volumeText == null ? null : _canonicalVolume(volumeText),
      title: _trailingTitle(clean, match.end),
    );
  }

  final volumeOnly = _volumeOnlyPattern.firstMatch(clean);
  return ParsedChapterName(
    numberDisplay: clean,
    volume: volumeOnly == null ? null : _canonicalVolume(volumeOnly.group(1)!),
  );
}

String _stripExtension(String name) =>
    name.replaceFirst(RegExp(r'\.[A-Za-z]{1,6}$'), '');

String _stripSeriesPrefix(String clean, String? seriesName) {
  final series = seriesName?.trim() ?? '';
  if (series.isEmpty) {
    return clean;
  }
  final lower = clean.toLowerCase();
  final lowerSeries = series.toLowerCase();
  if (!lower.startsWith(lowerSeries)) {
    return clean;
  }
  var rest = clean.substring(series.length);
  rest = rest.trimLeft();
  if (rest.isEmpty) {
    return clean;
  }
  const separators = <String>{'-', '–', '—', ':', '~'};
  if (separators.contains(rest[0])) {
    return rest.substring(1).trimLeft();
  }
  return clean;
}

String _stripBracketedTags(String clean) => clean
    .replaceAll(RegExp(r'\[[^\]]*\]'), ' ')
    .replaceAll(RegExp(r'\([^)]*\)'), ' ');

String? _trailingTitle(String clean, int from) {
  final rest = clean.substring(from).replaceFirst(RegExp(r'^[\s\-–—:~]+'), '');
  final title = rest.trim();
  return title.isEmpty ? null : title;
}

String _canonicalVolume(String raw) {
  final parsed = int.tryParse(raw);
  return parsed == null ? raw : parsed.toString();
}

final class _NumberedPattern {
  const _NumberedPattern(
    this.regex, {
    this.volumeGroup,
    required this.numberGroup,
  });

  final RegExp regex;

  /// Group holding the volume digits, or `null` for plain chapter patterns.
  final int? volumeGroup;
  final int numberGroup;
}

final RegExp _volumeOnlyPattern = RegExp(
  r'\bvol(?:ume)?\.?\s*(\d+)',
  caseSensitive: false,
);

final List<_NumberedPattern> _numberedPatterns = <_NumberedPattern>[
  // "Vol.03 Ch.012", "v03c012".
  _NumberedPattern(
    RegExp(
      r'(?:vol(?:ume)?\.?|v)\s*(\d+)\s*(?:-\s*)?'
      r'(?:ch(?:apter)?\.?\s*|c(?=\d)|#\s*)'
      r'(\d+(?:\.\d+)?)',
      caseSensitive: false,
    ),
    volumeGroup: 1,
    numberGroup: 2,
  ),
  // "Chapter 12", "Chapter 12.5 - The Return", "Ch.005", "Ch. 7",
  // "Episode 3".
  _NumberedPattern(
    RegExp(
      r'\b(?:chapter|chap|ch|episode|ep)\.?\s*#?\s*'
      r'(\d+(?:\.\d+)?)',
      caseSensitive: false,
    ),
    numberGroup: 1,
  ),
  // "#12".
  _NumberedPattern(RegExp(r'#\s*(\d+(?:\.\d+)?)'), numberGroup: 1),
  // "c012".
  _NumberedPattern(
    RegExp(r'(?:^|\s)c(\d+(?:\.\d+)?)', caseSensitive: false),
    numberGroup: 1,
  ),
  // Bare number: "012", "1.5".
  _NumberedPattern(RegExp(r'^(\d+(?:\.\d+)?)$'), numberGroup: 1),
];
