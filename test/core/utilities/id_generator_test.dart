import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/utilities/clock.dart';
import 'package:mori/core/utilities/id_generator.dart';
import 'package:uuid/uuid.dart';

final class _FixedClock implements Clock {
  _FixedClock(this._now);

  final DateTime _now;

  @override
  DateTime now() => _now;
}

void main() {
  group('SystemClock', () {
    test('returns UTC', () {
      expect(const SystemClock().now().isUtc, isTrue);
    });
  });

  group('UuidV7Generator', () {
    test('produces a valid version 7 UUID', () {
      final generator = UuidV7Generator(
        clock: _FixedClock(DateTime.utc(2026, 12, 7, 10, 15)),
      );

      final id = generator.generate();

      expect(Uuid.isValidUUID(fromString: id), isTrue);
      // Version nibble is the first character of the third group.
      expect(id[14], '7');
      // Variant nibble is the first character of the fourth group.
      expect('89ab', contains(id[19]));
    });

    test('encodes the clock time in the 48-bit prefix', () {
      final earlier = UuidV7Generator(
        clock: _FixedClock(DateTime.utc(2026, 12, 7, 10)),
      ).generate();
      final later = UuidV7Generator(
        clock: _FixedClock(DateTime.utc(2026, 12, 7, 11)),
      ).generate();

      expect(
        earlier.substring(0, 13).compareTo(later.substring(0, 13)),
        lessThan(0),
      );
    });

    test('ids generated in the same millisecond are distinct', () {
      final generator = UuidV7Generator(
        clock: _FixedClock(DateTime.utc(2026, 12, 7, 10)),
      );

      final ids = <String>{for (var i = 0; i < 200; i++) generator.generate()};

      expect(ids, hasLength(200));
    });
  });
}
