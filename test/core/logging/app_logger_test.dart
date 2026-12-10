import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/connection.dart';
import 'package:mori/core/logging/app_logger.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temp;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('mori_log_test_');
  });

  tearDown(() async {
    await AppLogger.reset();
    if (temp.existsSync()) {
      temp.deleteSync(recursive: true);
    }
  });

  test('an injected LOCALAPPDATA puts logs under MORI/logs', () async {
    final localAppData = Directory(p.join(temp.path, 'LocalAppData'))
      ..createSync();
    final paths = await DataPaths.resolve(
      environment: <String, String>{'LOCALAPPDATA': localAppData.path},
    );

    await AppLogger.init(logDirectory: paths.logs);
    AppLogger.log.info('probe line');

    expect(paths.logs.path, p.join(localAppData.path, kDataFolderName, 'logs'));

    final logFiles = paths.logs
        .listSync()
        .whereType<File>()
        .where((file) => p.basename(file.path).startsWith('mori-'))
        .toList();
    expect(logFiles, hasLength(1));
    expect(p.dirname(logFiles.single.path), paths.logs.path);
    expect(logFiles.single.readAsStringSync(), contains('probe line'));
  });

  test('init keeps only the seven newest log files', () async {
    final dir = Directory(p.join(temp.path, 'logs'))..createSync();
    for (var day = 1; day <= 9; day++) {
      File(p.join(dir.path, 'mori-2026-01-0$day.log'))
          .writeAsStringSync('older');
    }

    await AppLogger.init(logDirectory: dir);

    final remaining =
        dir
            .listSync()
            .whereType<File>()
            .map((file) => p.basename(file.path))
            .toList()
          ..sort();
    expect(remaining, hasLength(7));
    expect(remaining.first, 'mori-2026-01-03.log');
    expect(remaining.last, 'mori-2026-01-09.log');
  });
}
