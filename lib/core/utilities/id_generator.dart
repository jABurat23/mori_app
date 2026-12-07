import 'package:uuid/data.dart';
import 'package:uuid/uuid.dart';

import 'clock.dart';

/// Source of MORI ids.
///
/// MORI ids are UUIDv7 text (rule 1 in `AGENTS.md`), which sort by creation
/// time. Remote ids are stored as keys, never used as primary keys.
abstract interface class IdGenerator {
  /// Returns a fresh id.
  String generate();
}

/// RFC 9562 UUIDv7, with the timestamp taken from [clock].
///
/// Using the injected clock keeps generated ids in the same timeline as the
/// rows that carry them, and makes ordering assertions possible in tests.
final class UuidV7Generator implements IdGenerator {
  const UuidV7Generator({this.clock = const SystemClock()});

  final Clock clock;

  static const Uuid _uuid = Uuid();

  @override
  String generate() => _uuid.v7(
    config: V7Options(clock.now().toUtc().millisecondsSinceEpoch, null),
  );
}
