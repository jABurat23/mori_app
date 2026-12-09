/// Builds an FTS5 `MATCH` expression from untrusted search-box text.
///
/// FTS5 parses its input as a query language (`AND`, `OR`, `NEAR`, `*`, quotes),
/// so raw user text can change the query's meaning or raise a syntax error.
/// This turns every meaningful word into a quoted token:
///
/// * input is split on whitespace and each token is trimmed;
/// * control characters are removed;
/// * tokens with no letter, digit or combining mark are skipped because the
///   tokenizer would index nothing for them;
/// * every double quote is doubled to escape it;
/// * each token is wrapped in double quotes, and only the last one gets a `*`
///   prefix operator so the final word matches as a prefix while typing;
/// * tokens are joined with a single space, which FTS5 treats as implicit AND.
///
/// Returns `null` when nothing searchable remains, so callers can skip the
/// query entirely.
String? buildFtsMatchQuery(String input) {
  final tokens = <String>[];
  for (final raw in input.split(_whitespace)) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      continue;
    }
    final withoutControl = trimmed.replaceAll(_controlCharacters, '');
    if (withoutControl.isEmpty ||
        !_searchableCharacter.hasMatch(withoutControl)) {
      continue;
    }
    tokens.add(withoutControl);
  }

  if (tokens.isEmpty) {
    return null;
  }

  final terms = <String>[];
  for (var index = 0; index < tokens.length; index++) {
    final escaped = tokens[index].replaceAll('"', '""');
    final prefix = index == tokens.length - 1 ? '*' : '';
    terms.add('"$escaped"$prefix');
  }
  return terms.join(' ');
}

final RegExp _whitespace = RegExp(r'\s+');
final RegExp _controlCharacters = RegExp(r'[\x00-\x1F\x7F]');
final RegExp _searchableCharacter = RegExp(r'[\p{L}\p{N}\p{M}]', unicode: true);
