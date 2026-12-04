import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';

/// Inserts one manga and returns its id.
Future<String> _insertManga(
  AppDatabase db, {
  String id = 'manga-1',
  String title = 'Solo Leveling',
  String altTitles = '[]',
  String? author,
  String? description,
  String? coverPath,
  int updatedAt = 1000,
}) async {
  await db
      .into(db.manga)
      .insert(
        MangaCompanion.insert(
          id: id,
          title: title,
          altTitles: Value(altTitles),
          description: Value(description),
          author: Value(author),
          artist: Value(null),
          genres: Value('[]'),
          status: Value('ongoing'),
          year: Value(null),
          coverPath: Value(coverPath),
          coverUrl: Value(null),
          coverColor: Value(null),
          createdAt: 1000,
          updatedAt: updatedAt,
        ),
      );
  return id;
}

/// Runs a MATCH query and returns the matching manga ids.
Future<List<String>> _search(AppDatabase db, String query) async {
  final rows = await db
      .customSelect(
        'SELECT manga_id FROM manga_fts WHERE manga_fts MATCH ?',
        variables: [Variable<String>(query)],
      )
      .get();
  return rows.map((r) => r.read<String>('manga_id')).toList();
}

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  group('FTS5 availability', () {
    test('SQLite is built with FTS5', () async {
      final rows = await db.customSelect('PRAGMA compile_options').get();
      final options = rows
          .map((r) => r.read<String>('compile_options'))
          .toList();

      expect(
        options.any((o) => o.contains('ENABLE_FTS5')),
        isTrue,
        reason:
            'SQLite must be built with FTS5; search cannot work without it.',
      );

      // The startup schema must also have created the virtual table.
      final table = await db
          .customSelect(
            'SELECT name FROM sqlite_master '
            "WHERE type = 'table' AND name = 'manga_fts'",
          )
          .get();
      expect(table, hasLength(1));
    });
  });

  group('indexing on insert', () {
    test('found by title', () async {
      await _insertManga(db);
      expect(await _search(db, 'Leveling'), ['manga-1']);
    });

    test('found by an alternative title', () async {
      await _insertManga(
        db,
        altTitles: '["Na Honjaman Level Up", "Only I Level Up"]',
      );
      expect(await _search(db, 'Honjaman'), ['manga-1']);
    });

    test('found by author', () async {
      await _insertManga(db, author: 'Chugong');
      expect(await _search(db, 'Chugong'), ['manga-1']);
    });

    test('diacritics fold: Pokémon matches pokemon', () async {
      await _insertManga(db, title: 'Pokémon Adventures');
      expect(await _search(db, 'pokemon'), ['manga-1']);
    });
  });

  group('indexing on update', () {
    test('title update drops the old term and adds the new one', () async {
      await _insertManga(db, title: 'Old Title');
      expect(await _search(db, 'Old'), ['manga-1']);

      await (db.update(db.manga)..where((t) => t.id.equals('manga-1'))).write(
        const MangaCompanion(title: Value('Brand New Name')),
      );

      expect(await _search(db, 'Old'), isEmpty);
      expect(await _search(db, 'Brand'), ['manga-1']);
    });

    test(
      'updating only updated_at or cover_path does not change results',
      () async {
        await _insertManga(db, title: 'Stable Title');

        expect(await _search(db, 'Stable'), ['manga-1']);

        await (db.update(db.manga)..where((t) => t.id.equals('manga-1'))).write(
          MangaCompanion(
            updatedAt: const Value(9999),
            coverPath: const Value('/covers/new.webp'),
          ),
        );

        expect(await _search(db, 'Stable'), ['manga-1']);
        expect(await _search(db, 'Old'), isEmpty);
      },
    );
  });

  group('indexing on delete', () {
    test('deleting a manga removes it from search', () async {
      await _insertManga(db, title: 'Gone Forever');
      expect(await _search(db, 'Gone'), ['manga-1']);

      await (db.delete(db.manga)..where((t) => t.id.equals('manga-1'))).go();

      expect(await _search(db, 'Gone'), isEmpty);
    });
  });

  group('VACUUM', () {
    test('results are unchanged after VACUUM', () async {
      await _insertManga(
        db,
        altTitles: '["Na Honjaman Level Up"]',
        author: 'Chugong',
      );

      final beforeTitle = await _search(db, 'Leveling');
      final beforeAlt = await _search(db, 'Honjaman');
      final beforeAuthor = await _search(db, 'Chugong');

      await db.customStatement('VACUUM');

      expect(await _search(db, 'Leveling'), beforeTitle);
      expect(await _search(db, 'Honjaman'), beforeAlt);
      expect(await _search(db, 'Chugong'), beforeAuthor);
    });
  });
}
