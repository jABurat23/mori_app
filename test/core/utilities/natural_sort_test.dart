import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/utilities/natural_sort.dart';

void main() {
  group('naturalCompare', () {
    test('"2" sorts before "10"', () {
      expect(naturalCompare('2', '10'), lessThan(0));
      expect(naturalCompare('10', '2'), greaterThan(0));
    });

    test('"a2" sorts before "a10"', () {
      expect(naturalCompare('a2', 'a10'), lessThan(0));
      expect(naturalCompare('a10', 'a2'), greaterThan(0));
    });

    test('is case-insensitive', () {
      expect(naturalCompare('Page2', 'page10'), lessThan(0));
      expect(naturalCompare('PAGE10', 'page2'), greaterThan(0));
      expect(naturalCompare('ABC', 'abc'), lessThanOrEqualTo(0));
    });

    test('sorts page names the way readers expect', () {
      expect(
        naturalSorted(<String>[
          '10.jpg',
          '2.jpg',
          '1.jpg',
          'Page 10.png',
          'page 2.png',
        ]),
        <String>['1.jpg', '2.jpg', '10.jpg', 'page 2.png', 'Page 10.png'],
      );
    });

    test('equal names compare equal and zeros still order numerically', () {
      expect(naturalCompare('a02', 'a2'), isNot(0));
      expect(naturalCompare('a002', 'a10'), lessThan(0));
      expect(naturalCompare('same', 'same'), 0);
    });
  });
}
