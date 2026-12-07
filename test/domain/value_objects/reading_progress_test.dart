import 'package:flutter_test/flutter_test.dart';
import 'package:mori/domain/value_objects/reading_progress.dart';

void main() {
  group('ReadingProgress', () {
    test('accepts empty, boundary and partial values', () {
      expect(const ReadingProgress.none().isEmpty, isTrue);
      expect(ReadingProgress(pageIndex: 0, fraction: 0.0).pageIndex, 0);
      expect(ReadingProgress(pageIndex: 12, fraction: 1.0).fraction, 1.0);
      expect(ReadingProgress(pageIndex: 3).fraction, isNull);
      expect(ReadingProgress(fraction: 0.5).pageIndex, isNull);
    });

    test('rejects a negative page index', () {
      expect(
        () => ReadingProgress(pageIndex: -1),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('rejects fractions outside 0..1 and NaN', () {
      expect(
        () => ReadingProgress(fraction: -0.01),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => ReadingProgress(fraction: 1.01),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => ReadingProgress(fraction: double.nan),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('has value equality', () {
      expect(
        ReadingProgress(pageIndex: 2, fraction: 0.25),
        ReadingProgress(pageIndex: 2, fraction: 0.25),
      );
      expect(
        ReadingProgress(pageIndex: 2, fraction: 0.25).hashCode,
        ReadingProgress(pageIndex: 2, fraction: 0.25).hashCode,
      );
    });
  });
}
