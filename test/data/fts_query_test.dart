import 'package:flutter_test/flutter_test.dart';
import 'package:mori/data/fts_query.dart';

void main() {
  group('buildFtsMatchQuery', () {
    const cases = <({String input, String? expected})>[
      (input: 'One  Piece', expected: '"One" "Piece"*'),
      (input: 'one piece', expected: '"one" "piece"*'),
      (input: 'one', expected: '"one"*'),
      (input: '"foo" AND bar', expected: '"""foo""" "AND" "bar"*'),
      (input: '   ', expected: null),
      (input: '', expected: null),
      (input: '-', expected: null),
      (input: 'Pokémon', expected: '"Pokémon"*'),
      (input: '"', expected: null),
      (input: '""', expected: null),
      (input: '*', expected: null),
      (input: 'foo AND', expected: '"foo" "AND"*'),
      (input: 'NEAR(', expected: '"NEAR("*'),
      (input: 'title:x', expected: '"title:x"*'),
      (input: 'a OR b', expected: '"a" "OR" "b"*'),
      (input: '(', expected: null),
      (input: 'lone (', expected: '"lone"*'),
    ];

    for (final testCase in cases) {
      test('${testCase.input.isEmpty ? '<empty>' : testCase.input} -> '
          '${testCase.expected ?? 'null'}', () {
        expect(buildFtsMatchQuery(testCase.input), testCase.expected);
      });
    }

    test('removes control characters', () {
      expect(buildFtsMatchQuery('so\u0000lo'), '"solo"*');
    });

    test('only the last token gets a prefix', () {
      final match = buildFtsMatchQuery('one piece');

      expect(match, '"one" "piece"*');
      expect(match, isNot(contains('"one"*')));
    });
  });
}
