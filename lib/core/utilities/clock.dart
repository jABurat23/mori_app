/// Wall-clock abstraction.
///
/// Repositories take a [Clock] instead of calling `DateTime.now()` so that
/// timestamps are deterministic in tests. Times are always UTC — every
/// timestamp column stores epoch milliseconds (`docs/DATABASE.md` A3).
abstract interface class Clock {
  /// The current instant, in UTC.
  DateTime now();
}

/// The real clock. Use this in production wiring only.
final class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime now() => DateTime.now().toUtc();
}
