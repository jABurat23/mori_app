import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:logging/logging.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Local-only logging. See `AGENTS.md` §2 rule 6 — there is no remote reporting.
///
/// Logs are written to `<appSupport>/logs/mori-YYYY-MM-DD.log` and pruned to seven
/// days. Settings exposes "open log folder"; that is the entire diagnostics story, so
/// warnings and errors must be worth reading.
abstract final class AppLogger {
  static final Logger log = Logger('mori');

  static const int _retainDays = 7;

  static Directory? _directory;

  static Directory? get directory => _directory;

  static Future<void> init() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, 'logs'));
    await dir.create(recursive: true);
    _directory = dir;

    Logger.root.level = kDebugMode ? Level.ALL : Level.INFO;
    Logger.root.onRecord.listen(_write);
    _prune(dir);
  }

  static String get _today {
    final now = DateTime.now();
    final mm = now.month.toString().padLeft(2, '0');
    final dd = now.day.toString().padLeft(2, '0');
    return '${now.year}-$mm-$dd';
  }

  static void _write(LogRecord record) {
    final buffer = StringBuffer()
      ..write(record.time.toIso8601String())
      ..write(' [')
      ..write(record.level.name.padRight(7))
      ..write('] ')
      ..write(record.loggerName)
      ..write(': ')
      ..write(record.message);

    if (record.error != null) {
      buffer
        ..write('\n    error: ')
        ..write(record.error);
    }
    if (record.stackTrace != null) {
      buffer
        ..write('\n    stack: ')
        ..write(record.stackTrace);
    }

    final line = '$buffer\n';

    if (kDebugMode) {
      debugPrint(line.trimRight());
    }

    final dir = _directory;
    if (dir == null) {
      return;
    }
    try {
      File(p.join(dir.path, 'mori-$_today.log'))
          .writeAsStringSync(line, mode: FileMode.append, flush: true);
    } on FileSystemException {
      // Logging must never crash the app.
    }
  }

  static void _prune(Directory dir) {
    try {
      final files =
          dir
              .listSync()
              .whereType<File>()
              .where((f) => p.basename(f.path).startsWith('mori-'))
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));

      if (files.length <= _retainDays) {
        return;
      }
      for (final stale in files.take(files.length - _retainDays)) {
        stale.deleteSync();
      }
    } on FileSystemException {
      // Best-effort cleanup.
    }
  }
}
