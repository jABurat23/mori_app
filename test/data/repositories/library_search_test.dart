import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/data/repositories/drift_library_repository.dart';
import 'package:mori/data/repositories/drift_source_repository.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/read_models/library_item.dart';

import '../../support/repository_support.dart';

LibraryAddition _addition({
  required String key,
  required String title,
  List<String> altTitles = const <String>[],
  String? author,
  String? description,
}) => LibraryAddition(
  title: title,
  sourceId: 'local',
  sourceMangaKey: key,
  altTitles: altTitles,
  author: author,
  description: description,
);

void main() {
  late AppDatabase db;
  late DriftLibraryRepository library;

  setUp(() async {
    db = createTestDatabase();
    final clock = FixedClock(DateTime.utc(2026, 12, 7, 9, 30));
    final sources = DriftSourceRepository(db, clock: clock);
    await sources.upsert(testSource());
    library = DriftLibraryRepository(
      db,
      ids: SequentialIdGenerator(),
      clock: clock,
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<List<LibraryItem>> search(String query, {int limit = 50}) =>
      library.search(query, limit: limit);

  test('finds a title, an alternative title and an author', () async {
    await library.add(
      _addition(
        key: 'solo',
        title: 'Solo Leveling',
        altTitles: const <String>['Na Honjaman Level Up'],
        author: 'Chugong',
      ),
    );

    expect((await search('Leveling')).single.manga.title, 'Solo Leveling');
    expect((await search('Honjaman')).single.manga.title, 'Solo Leveling');
    expect((await search('Chugong')).single.manga.title, 'Solo Leveling');
  });

  test('folds diacritics: pokemon finds Pokémon', () async {
    await library.add(_addition(key: 'pokemon', title: 'Pokémon Adventures'));

    expect((await search('pokemon')).single.manga.title, 'Pokémon Adventures');
  });

  test('treats the last word as a prefix', () async {
    await library.add(_addition(key: 'one-piece', title: 'One Piece'));

    expect((await search('one pi')).single.manga.title, 'One Piece');
  });

  test('multiple words are ANDed', () async {
    await library.add(_addition(key: 'one-piece', title: 'One Piece'));
    await library.add(_addition(key: 'one-punch', title: 'One Punch Man'));

    final both = await search('one piece');
    expect(both.map((item) => item.manga.title), <String>['One Piece']);

    expect(await search('one naruto'), isEmpty);
  });

  test('extra whitespace does not change the query', () async {
    await library.add(_addition(key: 'one-piece', title: 'One Piece'));

    final padded = await search('  one   piece  ');
    final plain = await search('one piece');

    expect(
      padded.map((item) => item.manga.id),
      plain.map((item) => item.manga.id),
    );
  });

  test(
    'empty, whitespace-only and punctuation-only input return nothing',
    () async {
      await library.add(_addition(key: 'solo', title: 'Solo Leveling'));

      expect(await search(''), isEmpty);
      expect(await search('   '), isEmpty);
      expect(await search('-'), isEmpty);
      expect(await search('!@#\$%^&'), isEmpty);
    },
  );

  test('hostile input never throws', () async {
    await library.add(_addition(key: 'solo', title: 'Solo Leveling'));

    for (final query in <String>[
      '"',
      '""',
      '*',
      'foo AND',
      'NEAR(',
      'title:x',
      'a OR b',
      '-',
      'lone (',
    ]) {
      await expectLater(
        search(query),
        completes,
        reason: 'query must be escaped, not rejected: $query',
      );
    }
  });

  test('honours the limit', () async {
    await library.add(_addition(key: 'a', title: 'Naruto One'));
    await library.add(_addition(key: 'b', title: 'Naruto Two'));
    await library.add(_addition(key: 'c', title: 'Naruto Three'));

    expect(await search('naruto', limit: 2), hasLength(2));
    expect(await search('naruto', limit: 10), hasLength(3));
  });

  test('the limit counts library cards, not raw FTS hits', () async {
    // Three title hits that are not in the library outrank the two library
    // cards below. Limiting the FTS query before joining would return none.
    for (final key in <String>['nl-1', 'nl-2', 'nl-3']) {
      await library.add(_addition(key: key, title: 'Naruto $key'));
    }
    // Keep the manga rows and their FTS entries, drop only the cards.
    await db.delete(db.libraryEntries).go();

    await library.add(
      _addition(key: 'lib-1', title: 'Bleach', description: 'naruto'),
    );
    await library.add(
      _addition(key: 'lib-2', title: 'One Piece', description: 'naruto'),
    );

    final results = await search('naruto', limit: 2);

    expect(results, hasLength(2));
    expect(results.map((item) => item.manga.title).toSet(), <String>{
      'Bleach',
      'One Piece',
    });
  });

  test('a title hit ranks before a description-only hit', () async {
    await library.add(
      _addition(
        key: 'description-only',
        title: 'Bleach',
        description: 'A ninja called Naruto appears',
      ),
    );
    await library.add(_addition(key: 'title-hit', title: 'Naruto'));

    final results = await search('naruto');

    expect(results.map((item) => item.manga.title), <String>[
      'Naruto',
      'Bleach',
    ]);
  });

  test('a removed title disappears from search', () async {
    final item = await library.add(
      _addition(key: 'gone', title: 'Gone Forever'),
    );

    expect(await search('Gone'), hasLength(1));

    await library.remove(item.manga.id);

    expect(await search('Gone'), isEmpty);
  });
}
