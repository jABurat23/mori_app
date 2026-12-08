/// Collapses a title to the form used for duplicate detection.
///
/// Two titles are candidates for merging when this value matches. The
/// normaliser intentionally does not attempt translation, romanisation or
/// transliteration: those need a dictionary, not a string function.
///
/// * case is folded with [String.toLowerCase];
/// * every run of letters, digits and combining marks is kept;
/// * everything else (punctuation, symbols, whitespace) becomes one space;
/// * leading and trailing whitespace is removed.
///
/// So `Solo  Leveling!` and `solo-leveling` both become `solo leveling`.
/// Diacritics are preserved because Dart has no built-in Unicode
/// normalisation; the FTS tokenizer handles folding on the search side.
String normalizeTitle(String title) {
  final buffer = StringBuffer();
  var pendingSpace = false;

  for (final rune in title.toLowerCase().runes) {
    final character = String.fromCharCode(rune);
    if (_wordRune.hasMatch(character)) {
      if (pendingSpace && buffer.isNotEmpty) {
        buffer.write(' ');
      }
      buffer.write(character);
      pendingSpace = false;
    } else {
      pendingSpace = true;
    }
  }

  return buffer.toString();
}

final RegExp _wordRune = RegExp(r'[\p{L}\p{N}\p{M}]', unicode: true);
