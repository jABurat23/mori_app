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

/// Returns the current value, then advances. Used to prove ordering across
/// milliseconds without sleeping.
final class _SteppingClock implements Clock {
  _SteppingClock(this._now, this._step);

  DateTime _now;
  final Duration _step;

  @override
  DateTime now() {
    final value = _now;
    _now = _now.add(_step);
    return value;
  }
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

    test('100,000 ids in one millisecond are unique canonical UUIDv7', () {
      final generator = UuidV7Generator(
        clock: _FixedClock(DateTime.utc(2026, 12, 7, 10)),
      );

      final ids = <String>{};
      var allValid = true;
      for (var i = 0; i < 100000; i++) {
        final id = generator.generate();
        final canonical =
            Uuid.isValidUUID(fromString: id) &&
            id == id.toLowerCase() &&
            id.length == 36 &&
            id[8] == '-' &&
            id[13] == '-' &&
            id[18] == '-' &&
            id[23] == '-';
        // Version 7 in the high nibble of the third group, RFC 4122 variant in
        // the high bits of the fourth.
        final versioned = canonical && id[14] == '7' && '89ab'.contains(id[19]);
        if (!versioned) {
          allValid = false;
        }
        ids.add(id);
      }

      expect(ids, hasLength(100000));
      expect(allValid, isTrue);
    });

    test('ids sort strictly when the clock advances one millisecond', () {
      final generator = UuidV7Generator(
        clock: _SteppingClock(
          DateTime.utc(2026, 12, 7, 10),
          const Duration(milliseconds: 1),
        ),
      );

      var previous = generator.generate();
      for (var i = 0; i < 1000; i++) {
        final next = generator.generate();
        expect(next.compareTo(previous), greaterThan(0));
        previous = next;
      }
    });
  });
}
