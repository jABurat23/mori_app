import 'package:flutter_test/flutter_test.dart';
import 'package:mori/domain/value_objects/page_cache_ttl.dart';

void main() {
  test('defaults to 15 minutes when the key is missing', () {
    expect(pageUrlTtlFromConfig(const <String, Object?>{}), defaultPageUrlTtl);
    expect(defaultPageUrlTtl, const Duration(minutes: 15));
  });

  test('reads a positive integer of minutes', () {
    expect(
      pageUrlTtlFromConfig(const <String, Object?>{pageUrlTtlConfigKey: 5}),
      const Duration(minutes: 5),
    );
  });

  test('accepts an integral double', () {
    expect(
      pageUrlTtlFromConfig(const <String, Object?>{pageUrlTtlConfigKey: 2.0}),
      const Duration(minutes: 2),
    );
  });

  test('a non-positive value falls back to the default', () {
    for (final value in <Object?>[0, -1, 0.0, -3.5]) {
      expect(
        pageUrlTtlFromConfig(<String, Object?>{pageUrlTtlConfigKey: value}),
        defaultPageUrlTtl,
        reason: 'value $value',
      );
    }
  });

  test('a non-numeric or fractional value falls back to the default', () {
    for (final value in <Object?>['15', true, null, 1.5]) {
      expect(
        pageUrlTtlFromConfig(<String, Object?>{pageUrlTtlConfigKey: value}),
        defaultPageUrlTtl,
        reason: 'value $value',
      );
    }
  });
}
