import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mori/app/bootstrap.dart';
import 'package:mori/app/startup_result.dart';
import 'package:mori/core/database/connection.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import '../support/repository_support.dart';

const _pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

void _createRawDatabase(String path, {required int userVersion}) {
  final db = sqlite3.open(path);
  try {
    db.execute('CREATE TABLE probe (id INTEGER PRIMARY KEY);');
    db.execute('PRAGMA user_version = $userVersion;');
  } finally {
    db.close();
  }
}

int _userVersion(String path) {
  final db = sqlite3.open(path);
  try {
    return db.select('PRAGMA user_version;').single['user_version'] as int;
  } finally {
    db.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('mori_startup_test_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProviderChannel, (call) async {
          return switch (call.method) {
            'getTemporaryDirectory' => temp.path,
            'getApplicationSupportDirectory' => temp.path,
            _ => null,
          };
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProviderChannel, null);
    if (temp.existsSync()) {
      temp.deleteSync(recursive: true);
    }
  });

  /// A data root inside this test's temporary directory.
  DataPaths paths() {
    final root = Directory(p.join(temp.path, 'root'))
      ..createSync(recursive: true);
    return DataPaths(root);
  }

  test(
    'a fresh directory is ready and registers both builtin sources',
    () async {
      final result = await prepareStartup(
        paths: paths(),
        clock: FixedClock(DateTime.utc(2026, 12, 10, 12)),
      );

      expect(result, isA<StartupReady>());
      final database = (result as StartupReady).database;
      addTearDown(database.close);

      final sources = await database.select(database.sources).get();
      expect(
        sources.map((source) => source.id),
        containsAll(<String>['local', 'mangadex']),
      );
    },
  );

  test('a database from a newer build fails and is left untouched', () async {
    final dataPaths = paths();
    _createRawDatabase(dataPaths.databaseFile.path, userVersion: 5);

    final result = await prepareStartup(paths: dataPaths);

    expect(result, isA<StartupFailed>());
    final failure = (result as StartupFailed).failure;
    expect(failure.kind, StartupFailureKind.databaseTooNew);
    expect(failure.databasePath, dataPaths.databaseFile.path);
    expect(_userVersion(dataPaths.databaseFile.path), 5);
    expect(dataPaths.backups.existsSync(), isFalse);
  });

  test('a file of random bytes fails as cannotOpen', () async {
    final dataPaths = paths();
    dataPaths.databaseFile.writeAsBytesSync(
      List<int>.generate(512, (index) => (index * 31) % 256),
    );

    final result = await prepareStartup(paths: dataPaths);

    expect(result, isA<StartupFailed>());
    expect(
      (result as StartupFailed).failure.kind,
      StartupFailureKind.cannotOpen,
    );
  });

  test('startup removes an old orphan file from cache/http', () async {
    final dataPaths = paths();
    final clock = FixedClock(DateTime.utc(2026, 12, 10, 12));
    dataPaths.httpCache.createSync(recursive: true);
    final orphan = File(p.join(dataPaths.httpCache.path, 'orphan.bin'))
      ..writeAsBytesSync(<int>[1, 2, 3])
      ..setLastModifiedSync(clock.now().subtract(const Duration(minutes: 30)));

    final result = await prepareStartup(paths: dataPaths, clock: clock);

    expect(result, isA<StartupReady>());
    addTearDown((result as StartupReady).database.close);
    expect(orphan.existsSync(), isFalse);
  });

  test('a sweep error is logged and never fails startup', () async {
    final result = await prepareStartup(
      paths: paths(),
      runSweep: (cache) async => throw StateError('sweep exploded'),
    );

    expect(result, isA<StartupReady>());
    addTearDown((result as StartupReady).database.close);
  });
}
