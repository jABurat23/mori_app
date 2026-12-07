import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/core/database/connection.dart';
import 'package:mori/core/database/pre_migration_backup.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

const _pathProviderChannel = MethodChannel('plugins.flutter.io/path_provider');

/// Creates a raw database file with a given `user_version`, bypassing Drift.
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

  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('mori_open_test_');
  });

  tearDown(() {
    if (tempDir.existsSync()) {
      tempDir.deleteSync(recursive: true);
    }
  });

  /// `drift_flutter` and `path_provider` both ask the platform for a temporary
  /// directory; there is no plugin in a unit test, so answer for them.
  void mockPathProvider({String? supportDirectory}) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProviderChannel, (call) async {
          return switch (call.method) {
            'getTemporaryDirectory' => tempDir.path,
            'getApplicationSupportDirectory' =>
              supportDirectory ?? tempDir.path,
            _ => null,
          };
        });
  }

  setUp(() {
    mockPathProvider();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_pathProviderChannel, null);
  });

  group('AppDatabase.open', () {
    test('a fresh directory creates the database and no backup', () async {
      final db = await AppDatabase.open(dataDirectory: tempDir);
      addTearDown(db.close);

      expect(File(p.join(tempDir.path, 'mori.sqlite')).existsSync(), isTrue);
      expect(Directory(p.join(tempDir.path, 'backups')).existsSync(), isFalse);

      // Usable: a real write round-trips through the schema.
      await db
          .into(db.sources)
          .insert(
            SourcesCompanion.insert(
              id: 'src-1',
              displayName: 'Test Source',
              version: '1.0.0',
              kind: 'builtin',
              installedAt: 1000,
              updatedAt: 1000,
            ),
          );
      expect(await db.select(db.sources).get(), hasLength(1));

      final foreignKeys = await db
          .customSelect('PRAGMA foreign_keys;')
          .getSingle();
      expect(foreignKeys.read<int>('foreign_keys'), 1);
    });

    test('a newer database throws and is left untouched', () async {
      final databaseFile = File(p.join(tempDir.path, 'mori.sqlite'));
      _createRawDatabase(databaseFile.path, userVersion: 5);

      await expectLater(
        AppDatabase.open(dataDirectory: tempDir, targetVersion: 1),
        throwsA(isA<DatabaseTooNewException>()),
      );

      expect(_userVersion(databaseFile.path), 5);
      expect(Directory(p.join(tempDir.path, 'backups')).existsSync(), isFalse);
    });

    test('an upgrade keeps its backup after open returns', () async {
      // Build a real v1 database, then pretend this build targets v2.
      final first = await AppDatabase.open(dataDirectory: tempDir);
      await first.close();

      final db = await AppDatabase.open(
        dataDirectory: tempDir,
        targetVersion: 2,
      );
      addTearDown(db.close);

      final backup = File(
        p.join(tempDir.path, 'backups', 'pre-migration-v1.db'),
      );
      expect(backup.existsSync(), isTrue);
      expect(backup.lengthSync(), greaterThan(0));
    });

    test('retention prunes only stale pre-migration backups', () async {
      final first = await AppDatabase.open(dataDirectory: tempDir);
      await first.close();

      final backupDir = Directory(p.join(tempDir.path, 'backups'));
      backupDir.createSync(recursive: true);

      final now = DateTime.now();
      final stale = File(p.join(backupDir.path, 'pre-migration-v1.db'))
        ..writeAsStringSync('stale');
      stale.setLastModifiedSync(now.subtract(const Duration(days: 15)));

      final recent = File(p.join(backupDir.path, 'pre-migration-v0.db'))
        ..writeAsStringSync('recent');
      recent.setLastModifiedSync(now.subtract(const Duration(days: 13)));

      final other = File(p.join(backupDir.path, 'notes.txt'))
        ..writeAsStringSync('not a backup');
      other.setLastModifiedSync(now.subtract(const Duration(days: 20)));

      final db = await AppDatabase.open(dataDirectory: tempDir, now: now);
      addTearDown(db.close);

      expect(stale.existsSync(), isFalse);
      expect(recent.existsSync(), isTrue);
      expect(other.existsSync(), isTrue);
    });
  });

  group('pruneOldBackups', () {
    final now = DateTime(2026, 1, 15, 12);

    File seed(Directory dir, String name, DateTime modified) {
      final file = File(p.join(dir.path, name))
        ..writeAsStringSync('backup')
        ..setLastModifiedSync(modified);
      return file;
    }

    test('a file exactly at the boundary is kept', () async {
      final dir = Directory(p.join(tempDir.path, 'backups'))..createSync();
      final boundary = seed(
        dir,
        'pre-migration-v1.db',
        now.subtract(const Duration(days: 14)),
      );
      final justOver = seed(
        dir,
        'pre-migration-v2.db',
        now.subtract(const Duration(days: 14, seconds: 1)),
      );

      final deleted = await pruneOldBackups(dir, now: now);

      expect(deleted, 1);
      expect(boundary.existsSync(), isTrue);
      expect(justOver.existsSync(), isFalse);
    });

    test('a missing directory is not an error', () async {
      final dir = Directory(p.join(tempDir.path, 'nope'));

      expect(await pruneOldBackups(dir, now: now), 0);
      expect(dir.existsSync(), isFalse);
    });

    test('an empty directory deletes nothing', () async {
      final dir = Directory(p.join(tempDir.path, 'backups'))..createSync();

      expect(await pruneOldBackups(dir, now: now), 0);
    });

    test('files that are not pre-migration backups are ignored', () async {
      final dir = Directory(p.join(tempDir.path, 'backups'))..createSync();
      final old = now.subtract(const Duration(days: 90));
      final notes = seed(dir, 'notes.txt', old);
      final other = seed(dir, 'pre-migration-v1.db-wal', old);
      final real = seed(dir, 'pre-migration-v3.db', old);

      final deleted = await pruneOldBackups(dir, now: now);

      expect(deleted, 1);
      expect(notes.existsSync(), isTrue);
      expect(other.existsSync(), isTrue);
      expect(real.existsSync(), isFalse);
    });
  });

  group('resolveDataDirectory', () {
    test('LOCALAPPDATA is joined with the MORI folder', () async {
      final localAppData = Directory(p.join(tempDir.path, 'LocalAppData'));
      localAppData.createSync();

      final resolved = await resolveDataDirectory(
        environment: {'LOCALAPPDATA': localAppData.path},
      );

      expect(resolved.path, p.join(localAppData.path, kDataFolderName));
      expect(resolved.existsSync(), isTrue);
    });

    test('a missing LOCALAPPDATA falls back to app support', () async {
      final support = Directory(p.join(tempDir.path, 'support'));
      support.createSync();
      mockPathProvider(supportDirectory: support.path);

      final resolved = await resolveDataDirectory(environment: const {});

      expect(resolved.path, support.path);
    });

    test('an empty LOCALAPPDATA falls back to app support', () async {
      final support = Directory(p.join(tempDir.path, 'support'));
      support.createSync();
      mockPathProvider(supportDirectory: support.path);

      final resolved = await resolveDataDirectory(
        environment: const {'LOCALAPPDATA': '   '},
      );

      expect(resolved.path, support.path);
    });
  });
}
