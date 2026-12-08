import 'package:drift/native.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/core/utilities/clock.dart';
import 'package:mori/core/utilities/id_generator.dart';
import 'package:mori/domain/entities/source.dart';
import 'package:mori/domain/enums/source_kind.dart';

AppDatabase createTestDatabase() =>
    AppDatabase.forTesting(NativeDatabase.memory());

/// A clock that only moves when a test moves it.
final class FixedClock implements Clock {
  FixedClock(this._now);

  DateTime _now;

  @override
  DateTime now() => _now;

  void advance(Duration duration) => _now = _now.add(duration);

  void set(DateTime value) => _now = value;
}

/// Predictable ids for tests that assert relationships, not UUID format.
final class SequentialIdGenerator implements IdGenerator {
  SequentialIdGenerator({this.prefix = 'test-id'});

  final String prefix;
  int _next = 0;

  @override
  String generate() {
    _next += 1;
    return '$prefix-$_next';
  }
}

/// Returns the same id every time.
///
/// A multi-row write that assigns ids will collide on the second row, which is
/// exactly what the atomicity tests need: the failure happens mid-transaction,
/// after earlier rows have already been written.
final class RepeatingIdGenerator implements IdGenerator {
  const RepeatingIdGenerator(this.id);

  final String id;

  @override
  String generate() => id;
}

Source testSource({
  String id = 'local',
  String displayName = 'Local Files',
  SourceKind kind = SourceKind.local,
  bool enabled = true,
}) => Source(
  id: id,
  displayName: displayName,
  version: '1.0.0',
  kind: kind,
  enabled: enabled,
  installedAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
);
