import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/data/repositories/drift_fetch_cache_repository.dart';
import 'package:mori/domain/entities/cached_response.dart';

import '../../support/repository_support.dart';

void main() {
  late AppDatabase db;
  late FixedClock clock;
  late Directory root;
  late Directory cacheDirectory;
  late DriftFetchCacheRepository cache;

  setUp(() async {
    db = createTestDatabase();
    clock = FixedClock(DateTime.utc(2026, 12, 10, 9));
    root = await Directory.systemTemp.createTemp('mori_fetch_cache_');
    cacheDirectory = Directory('${root.path}${Platform.pathSeparator}http');
    cache = DriftFetchCacheRepository(
      db,
      clock: clock,
      cacheDirectory: cacheDirectory,
    );
  });

  tearDown(() async {
    await db.close();
    if (root.existsSync()) {
      root.deleteSync(recursive: true);
    }
  });

  CachedResponse cached({
    String key = 'k1',
    String sourceId = 'local',
    List<int> body = const <int>[],
    DateTime? expiresAt,
  }) => CachedResponse(
    cacheKey: key,
    sourceId: sourceId,
    url: 'https://example.test/$key',
    statusCode: 200,
    contentType: 'application/octet-stream',
    body: Uint8List.fromList(body),
    fetchedAt: clock.now(),
    expiresAt: expiresAt,
  );

  List<int> bytes(int length, {int value = 0x61}) =>
      List<int>.filled(length, value);

  File cacheFile(String name) =>
      File('${cacheDirectory.path}${Platform.pathSeparator}$name');

  Future<FetchCacheData> rowFor(String key) => (db.select(
    db.sourceFetchCache,
  )..where((t) => t.cacheKey.equals(key))).getSingle();

  test('stores a small valid UTF-8 body inline', () async {
    await cache.put(cached(body: utf8.encode('hello world')));

    final row = await rowFor('k1');
    expect(row.bodyInline, 'hello world');
    expect(row.bodyPath, isNull);

    final entry = await cache.get('k1');
    expect(entry, isNotNull);
    expect(entry!.body, utf8.encode('hello world'));
    expect(entry.contentType, 'application/octet-stream');
    expect(entry.fetchedAt, clock.now());
  });

  test('stores a binary body in a file and reads it back', () async {
    final body = <int>[0xff, 0xfe, 0x00, 0x01];
    await cache.put(cached(body: body));

    final row = await rowFor('k1');
    expect(row.bodyInline, isNull);
    expect(row.bodyPath, 'k1.bin');
    expect(cacheFile('k1.bin').readAsBytesSync(), body);

    final entry = await cache.get('k1');
    expect(entry!.body, body);
  });

  test('stores a large UTF-8 body in a file', () async {
    final body = bytes(64 * 1024 + 1);
    await cache.put(cached(body: body));

    final row = await rowFor('k1');
    expect(row.bodyPath, 'k1.bin');
    expect(row.bodyInline, isNull);
    expect(cacheFile('k1.bin').lengthSync(), body.length);
  });

  test('a replacement swaps a file for an inline body', () async {
    await cache.put(cached(body: <int>[0xff, 0xfe]));
    expect(cacheFile('k1.bin').existsSync(), isTrue);

    await cache.put(cached(body: utf8.encode('small')));

    expect(cacheFile('k1.bin').existsSync(), isFalse);
    expect((await cache.get('k1'))!.body, utf8.encode('small'));
  });

  test('a file replacement overwrites the same file', () async {
    await cache.put(cached(body: <int>[0xff, 0x01]));
    clock.advance(const Duration(minutes: 1));
    await cache.put(cached(body: <int>[0xfe, 0x02]));

    expect(cacheFile('k1.bin').readAsBytesSync(), <int>[0xfe, 0x02]);
    expect((await cache.get('k1'))!.body, <int>[0xfe, 0x02]);
    expect(cacheFile('k1.bin').existsSync(), isTrue);
  });

  test('get returns null once the file is gone', () async {
    await cache.put(cached(body: <int>[0xff]));

    cacheFile('k1.bin').deleteSync();

    expect(await cache.get('k1'), isNull);
  });

  test('get returns null for an unknown key', () async {
    expect(await cache.get('nothing'), isNull);
  });

  test('deleteForSource removes that source only', () async {
    await cache.put(cached(key: 'a', body: <int>[0xff]));
    await cache.put(cached(key: 'b', sourceId: 'other', body: <int>[0xff]));

    await cache.deleteForSource('local');

    expect(await db.select(db.sourceFetchCache).get(), hasLength(1));
    expect((await rowFor('b')).cacheKey, 'b');
    expect(cacheFile('a.bin').existsSync(), isFalse);
    expect(cacheFile('b.bin').existsSync(), isTrue);
  });

  test('sweep deletes expired rows and their files', () async {
    await cache.put(
      cached(
        key: 'old',
        body: <int>[0xff],
        expiresAt: clock.now().subtract(const Duration(minutes: 1)),
      ),
    );
    await cache.put(cached(key: 'keep', body: <int>[0xff]));

    final result = await cache.sweep();

    expect(result.expiredRows, 1);
    expect(result.bytesFreed, 1);
    expect(await db.select(db.sourceFetchCache).get(), hasLength(1));
    expect(cacheFile('old.bin').existsSync(), isFalse);
    expect(cacheFile('keep.bin').existsSync(), isTrue);
  });

  test('a row that expires exactly now is not expired', () async {
    await cache.put(
      cached(key: 'edge', body: <int>[0xff], expiresAt: clock.now()),
    );

    final result = await cache.sweep();

    expect(result.expiredRows, 0);
    expect(await db.select(db.sourceFetchCache).get(), hasLength(1));
  });

  test(
    'sweep deletes an aged orphan .bin file and leaves other files alone',
    () async {
      await cache.put(cached(key: 'keep', body: <int>[0xff]));
      cacheFile('orphan.bin').writeAsBytesSync(<int>[1, 2, 3]);
      cacheFile(
        'orphan.bin',
      ).setLastModifiedSync(clock.now().subtract(const Duration(minutes: 11)));
      cacheFile('notes.txt').writeAsStringSync('do not delete');

      final result = await cache.sweep();

      expect(result.orphanFiles, 1);
      expect(result.bytesFreed, 3);
      expect(cacheFile('orphan.bin').existsSync(), isFalse);
      expect(cacheFile('keep.bin').existsSync(), isTrue);
      expect(cacheFile('notes.txt').existsSync(), isTrue);
    },
  );

  test('sweep keeps a young orphan and deletes an old one', () async {
    cacheDirectory.createSync(recursive: true);
    cacheFile('young.bin').writeAsBytesSync(<int>[1, 2, 3]);
    cacheFile('young.bin')
        .setLastModifiedSync(clock.now().subtract(const Duration(minutes: 5)));
    cacheFile('old.bin').writeAsBytesSync(<int>[4, 5, 6]);
    cacheFile('old.bin')
        .setLastModifiedSync(clock.now().subtract(const Duration(minutes: 11)));

    final result = await cache.sweep();

    expect(result.orphanFiles, 1);
    expect(result.bytesFreed, 3);
    expect(cacheFile('young.bin').existsSync(), isTrue);
    expect(cacheFile('old.bin').existsSync(), isFalse);
  });

  test('sweep deletes rows whose file is missing', () async {
    await cache.put(cached(key: 'dangling', body: <int>[0xff]));
    cacheFile('dangling.bin').deleteSync();

    final result = await cache.sweep();

    expect(result.danglingRows, 1);
    expect(await db.select(db.sourceFetchCache).get(), isEmpty);
  });

  test('sweep evicts the oldest file first and stops under the cap', () async {
    for (final key in <String>['oldest', 'middle', 'newest']) {
      await cache.put(cached(key: key, body: bytes(1000, value: 0xff)));
      clock.advance(const Duration(minutes: 1));
    }

    final result = await cache.sweep(maxBytes: 2000);

    expect(result.evictedRows, 1);
    expect(result.bytesFreed, 1000);
    final remaining = await db.select(db.sourceFetchCache).get();
    expect(remaining.map((row) => row.cacheKey), <String>['middle', 'newest']);
    expect(cacheFile('oldest.bin').existsSync(), isFalse);
    expect(cacheFile('middle.bin').existsSync(), isTrue);
    expect(cacheFile('newest.bin').existsSync(), isTrue);
  });

  test('sweep evicts more when one eviction is not enough', () async {
    for (final key in <String>['a', 'b', 'c']) {
      await cache.put(cached(key: key, body: bytes(1000, value: 0xff)));
      clock.advance(const Duration(minutes: 1));
    }

    final result = await cache.sweep(maxBytes: 1000);

    expect(result.evictedRows, 2);
    expect((await db.select(db.sourceFetchCache).get()).single.cacheKey, 'c');
  });

  test('a poisoned body_path never touches a file outside the cache', () async {
    final outside = File('${root.path}${Platform.pathSeparator}outside.txt');
    outside.writeAsStringSync('safe');

    await db
        .into(db.sourceFetchCache)
        .insert(
          SourceFetchCacheCompanion.insert(
            cacheKey: 'evil',
            sourceId: 'local',
            url: 'https://example.test/evil',
            statusCode: 200,
            bodyPath: const Value('../outside.txt'),
            fetchedAt: clock.now().millisecondsSinceEpoch,
          ),
        );

    expect(await cache.get('evil'), isNull);

    final result = await cache.sweep();

    expect(result.danglingRows, 1);
    expect(outside.existsSync(), isTrue);
    expect(outside.readAsStringSync(), 'safe');
    expect(await db.select(db.sourceFetchCache).get(), isEmpty);
  });

  test('a failed row write leaves no orphan file', () async {
    await db.customStatement(
      'CREATE TRIGGER fail_fetch_cache_insert BEFORE INSERT ON '
      'source_fetch_cache BEGIN SELECT RAISE(ABORT, \'boom\'); END;',
    );

    await expectLater(
      cache.put(cached(body: <int>[0xff, 0xfe])),
      throwsA(isA<Exception>()),
    );

    expect(cacheDirectory.existsSync(), isTrue);
    expect(
      cacheDirectory.listSync().whereType<File>().where(
        (file) => file.path.endsWith('.bin'),
      ),
      isEmpty,
    );
    expect(await db.select(db.sourceFetchCache).get(), isEmpty);
  });

  test('rejects a cache key that would escape the cache directory', () async {
    await expectLater(
      cache.put(cached(key: '../evil', body: <int>[0xff])),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('isExpired is strictly after expiresAt', () {
    final base = CachedResponse(
      cacheKey: 'k',
      sourceId: 's',
      url: 'u',
      statusCode: 200,
      body: Uint8List(0),
      fetchedAt: DateTime.utc(2026),
      expiresAt: DateTime.utc(2026, 12, 10, 10),
    );

    expect(base.isExpired(DateTime.utc(2026, 12, 10, 10)), isFalse);
    expect(base.isExpired(DateTime.utc(2026, 12, 10, 10, 0, 1)), isTrue);
    expect(base.isExpired(DateTime.utc(2026, 12, 10, 9, 59)), isFalse);
  });
}
