import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/pre_migration_backup.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

/// Creates a database file at [path] with [userVersion] and a single `manga` row.
void _createDatabase(String path, {required int userVersion, String? title}) {
  final db = sqlite3.open(path);
  try {
    db.execute('CREATE TABLE manga (id TEXT PRIMARY KEY, title TEXT);');
    if (title != null) {
      db.execute(
        "INSERT INTO manga (id, title) VALUES ('m-1', '${title.replaceAll("'", "''")}');",
      );
    }
    db.execute('PRAGMA user_version = $userVersion;');
  } finally {
    db.close();
  }
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('mori_backup_test_');
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  Directory backupDir() => Directory(p.join(tempDir.path, 'backups'));

  test('missing file returns null', () async {
    final dbFile = File(p.join(tempDir.path, 'mori.sqlite'));

    final result = await backupIfUpgrading(
      dbFile: dbFile,
      targetVersion: 1,
      backupDir: backupDir(),
    );

    expect(result, isNull);
    expect(backupDir().existsSync(), isFalse);
  });

  test('fresh empty file returns null', () async {
    final dbFile = File(p.join(tempDir.path, 'mori.sqlite'));
    await dbFile.create();

    final result = await backupIfUpgrading(
      dbFile: dbFile,
      targetVersion: 1,
      backupDir: backupDir(),
    );

    expect(result, isNull);
    expect(backupDir().existsSync(), isFalse);
  });

  test('same version returns null', () async {
    final dbFile = File(p.join(tempDir.path, 'mori.sqlite'));
    _createDatabase(dbFile.path, userVersion: 1);

    final result = await backupIfUpgrading(
      dbFile: dbFile,
      targetVersion: 1,
      backupDir: backupDir(),
    );

    expect(result, isNull);
    expect(backupDir().existsSync(), isFalse);
  });

  test('older version backs up rows still in the WAL', () async {
    final dbFile = File(p.join(tempDir.path, 'mori.sqlite'));

    // Keep the writer open so the row is committed to the WAL but not
    // checkpointed into the main database file.
    final writer = sqlite3.open(dbFile.path);
    addTearDown(writer.close);
    writer.execute('PRAGMA journal_mode = WAL;');
    writer.execute('PRAGMA wal_autocheckpoint = 0;');
    writer.execute('CREATE TABLE manga (id TEXT PRIMARY KEY, title TEXT);');
    writer.execute(
      "INSERT INTO manga (id, title) VALUES ('m-1', 'Uncheckpointed');",
    );
    writer.execute('PRAGMA user_version = 1;');

    expect(File('${dbFile.path}-wal').existsSync(), isTrue);

    final result = await backupIfUpgrading(
      dbFile: dbFile,
      targetVersion: 2,
      backupDir: backupDir(),
    );

    expect(result, isNotNull);
    final copy = sqlite3.open(result!.path);
    addTearDown(copy.close);
    final rows = copy.select('SELECT title FROM manga;');
    expect(rows, hasLength(1));
    expect(rows.single['title'], 'Uncheckpointed');
  });

  test('newer version throws and creates no backup', () async {
    final dbFile = File(p.join(tempDir.path, 'mori.sqlite'));
    _createDatabase(dbFile.path, userVersion: 3, title: 'From the future');

    await expectLater(
      backupIfUpgrading(
        dbFile: dbFile,
        targetVersion: 2,
        backupDir: backupDir(),
      ),
      throwsA(isA<DatabaseTooNewException>()),
    );

    expect(backupDir().existsSync(), isFalse);
  });

  test('an existing backup target is replaced', () async {
    final dbFile = File(p.join(tempDir.path, 'mori.sqlite'));
    _createDatabase(dbFile.path, userVersion: 1, title: 'Kept');

    final dir = backupDir();
    await dir.create(recursive: true);
    final target = File(p.join(dir.path, 'pre-migration-v1.db'));
    await target.writeAsString('stale junk');
    await File('${target.path}-wal').writeAsString('stale wal');
    await File('${target.path}-shm').writeAsString('stale shm');

    final result = await backupIfUpgrading(
      dbFile: dbFile,
      targetVersion: 2,
      backupDir: dir,
    );

    expect(result, isNotNull);
    expect(result!.path, target.path);

    final copy = sqlite3.open(result.path);
    addTearDown(copy.close);
    expect(copy.select('SELECT title FROM manga;').single['title'], 'Kept');
    expect(copy.select('PRAGMA user_version;').single['user_version'], 1);
  });

  test('a backup directory containing an apostrophe works', () async {
    final dbFile = File(p.join(tempDir.path, 'mori.sqlite'));
    _createDatabase(dbFile.path, userVersion: 1, title: 'Apostrophe');

    final dir = Directory(p.join(tempDir.path, "backups'odd"));
    final result = await backupIfUpgrading(
      dbFile: dbFile,
      targetVersion: 2,
      backupDir: dir,
    );

    expect(result, isNotNull);
    expect(result!.existsSync(), isTrue);

    final copy = sqlite3.open(result.path);
    addTearDown(copy.close);
    expect(
      copy.select('SELECT title FROM manga;').single['title'],
      'Apostrophe',
    );
  });
}
