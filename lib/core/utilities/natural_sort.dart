/// Natural (human) ordering for page and chapter names.
///
/// `2.jpg` sorts before `10.jpg`, `a2` before `a10`, and case is ignored, so
/// `Page2` and `page10` interleave the way a file manager shows them.
/// Lexicographic sort is the #1 bug in every local reader
/// (`docs/SOURCES.md` §4.1); this is the one implementation, tested in
/// `test/core/utilities/natural_sort_test.dart`.
int naturalCompare(String a, String b) {
  final left = a.toLowerCase();
  final right = b.toLowerCase();
  var i = 0;
  var j = 0;

  while (i < left.length && j < right.length) {
    final ca = left.codeUnitAt(i);
    final cb = right.codeUnitAt(j);

    if (_isDigit(ca) && _isDigit(cb)) {
      // Compare the whole digit runs numerically: strip leading zeros, then
      // the longer run is the larger number, then lexicographic decides.
      var iEnd = i;
      while (iEnd < left.length && _isDigit(left.codeUnitAt(iEnd))) {
        iEnd++;
      }
      var jEnd = j;
      while (jEnd < right.length && _isDigit(right.codeUnitAt(jEnd))) {
        jEnd++;
      }
      final runA = _stripLeadingZeros(left.substring(i, iEnd));
      final runB = _stripLeadingZeros(right.substring(j, jEnd));
      if (runA.length != runB.length) {
        return runA.length - runB.length;
      }
      final byRun = runA.compareTo(runB);
      if (byRun != 0) {
        return byRun;
      }
      // Equal numbers ("02" vs "2"): keep scanning; the shorter raw run
      // breaks the tie only if everything else matches.
      i = iEnd;
      j = jEnd;
      continue;
    }

    if (ca != cb) {
      return ca - cb;
    }
    i++;
    j++;
  }

  final remaining = (left.length - i) - (right.length - j);
  if (remaining != 0) {
    return remaining;
  }
  // All compared chunks were equal up to case, so fall back to raw length of
  // the strings, then plain code units for a total order.
  if (a.length != b.length) {
    return a.length - b.length;
  }
  return a.compareTo(b);
}

/// Sorts [values] with [naturalCompare], returning a new list.
List<String> naturalSorted(Iterable<String> values) {
  final sorted = <String>[...values]..sort(naturalCompare);
  return sorted;
}

bool _isDigit(int codeUnit) => codeUnit >= 0x30 && codeUnit <= 0x39;

String _stripLeadingZeros(String run) {
  var start = 0;
  while (start < run.length - 1 && run.codeUnitAt(start) == 0x30) {
    start++;
  }
  return run.substring(start);
}
