import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/core/database/connection.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('mori_connection_test_');
  });

  tearDown(() async {
    await tempDir.delete(recursive: true);
  });

  test(
    'file database gets the connection PRAGMAs, then foreign_keys',
    () async {
      final dbFile = File(p.join(tempDir.path, 'mori.sqlite'));
      final db = AppDatabase.forTesting(
        NativeDatabase(dbFile, setup: applyConnectionPragmas),
      );
      addTearDown(db.close);

      // Touch the database so `beforeOpen` has run.
      await db.select(db.manga).get();

      final journal = await db.customSelect('PRAGMA journal_mode;').getSingle();
      expect(journal.read<String>('journal_mode'), 'wal');

      final synchronous = await db
          .customSelect('PRAGMA synchronous;')
          .getSingle();
      expect(synchronous.read<int>('synchronous'), 1);

      // `PRAGMA busy_timeout` reports its value under the column `timeout`.
      final busyTimeout = await db
          .customSelect('PRAGMA busy_timeout;')
          .getSingle();
      expect(busyTimeout.read<int>('timeout'), 5000);

      final tempStore = await db.customSelect('PRAGMA temp_store;').getSingle();
      expect(tempStore.read<int>('temp_store'), 2);

      final foreignKeys = await db
          .customSelect('PRAGMA foreign_keys;')
          .getSingle();
      expect(foreignKeys.read<int>('foreign_keys'), 1);
    },
  );
}
