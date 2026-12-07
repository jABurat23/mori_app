/// Timestamps are stored as epoch milliseconds, UTC (`docs/DATABASE.md` A3).
DateTime dateTimeFromEpochMillis(int millis) =>
    DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);

int epochMillisFromDateTime(DateTime value) =>
    value.toUtc().millisecondsSinceEpoch;
