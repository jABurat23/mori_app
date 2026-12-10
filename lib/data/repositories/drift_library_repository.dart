import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../core/utilities/clock.dart';
import '../../core/utilities/id_generator.dart';
import '../../domain/commands/library_addition.dart';
import '../../domain/commands/source_link_addition.dart';
import '../../domain/entities/library_entry.dart';
import '../../domain/entities/manga.dart';
import '../../domain/entities/manga_source.dart';
import '../../domain/enums/library_sort.dart';
import '../../domain/enums/library_status.dart';
import '../../domain/exceptions/entity_not_found_exception.dart';
import '../../domain/exceptions/library_entry_exists_exception.dart';
import '../../domain/read_models/library_item.dart';
import '../../domain/repositories/library_repository.dart';
import '../../domain/value_objects/title_normalizer.dart';
import '../chapter_writer.dart';
import '../cover_files.dart';
import '../fts_query.dart';
import '../mappers/library_mapper.dart';
import '../mappers/manga_mapper.dart';
import '../mappers/manga_source_mapper.dart';

/// Drift-backed [LibraryRepository].
final class DriftLibraryRepository implements LibraryRepository {
  DriftLibraryRepository(this._db, {required this.ids, required this.clock})
    : _writer = ChapterWriter(_db, ids: ids, clock: clock);

  final AppDatabase _db;
  final IdGenerator ids;
  final Clock clock;
  final ChapterWriter _writer;

  @override
  Stream<List<LibraryItem>> watchLibrary({
    LibraryStatus? status,
    bool favoritesOnly = false,
    LibrarySort sort = LibrarySort.recentlyRead,
  }) {
    final query = _baseQuery();
    if (status != null) {
      query.where(_db.libraryEntries.status.equals(status.storageValue));
    }
    if (favoritesOnly) {
      query.where(_db.libraryEntries.isFavorite.equals(true));
    }
    final ordering = _orderFor(sort);
    if (ordering.isNotEmpty) {
      query.orderBy(ordering);
    }

    final items = query.watch().map(_toItems);
    // Normalised titles have no SQL equivalent, so the alphabetical order is
    // applied to the emitted list instead of the query.
    return sort == LibrarySort.title ? items.map(_sortedByTitle) : items;
  }

  @override
  Future<List<LibraryItem>> search(String query, {int limit = 50}) async {
    final match = buildFtsMatchQuery(query);
    if (match == null) {
      return const <LibraryItem>[];
    }

    final ranked = await _db
        .customSelect(
          // The library join belongs inside the FTS query: limiting first and
          // filtering afterwards would count hits that are not library cards,
          // returning fewer than `limit` results.
          'SELECT manga_fts.manga_id FROM manga_fts '
          'JOIN library_entries '
          'ON library_entries.manga_id = manga_fts.manga_id '
          'WHERE manga_fts MATCH ? ORDER BY rank LIMIT ?',
          variables: [Variable<String>(match), Variable<int>(limit)],
          readsFrom: {_db.mangaFts, _db.libraryEntries},
        )
        .get();
    final ids = <String>[
      for (final row in ranked) row.read<String>('manga_id'),
    ];
    if (ids.isEmpty) {
      return const <LibraryItem>[];
    }

    // One query for every hit, then reorder by the FTS rank instead of relying
    // on the database to preserve the IN-clause order.
    final rows =
        await (_baseQuery()..where(_db.libraryEntries.mangaId.isIn(ids))).get();
    final byId = <String, LibraryItem>{};
    for (final row in rows) {
      final item = _itemFrom(row);
      byId[item.manga.id] = item;
    }
    // A hit without a library entry was filtered by the inner join, so it is
    // skipped rather than returned as a partial card.
    return <LibraryItem>[
      for (final id in ids)
        if (byId[id] != null) byId[id]!,
    ];
  }

  @override
  Future<void> reorder(List<String> mangaIdsInOrder) async {
    await _db.transaction(() async {
      for (var index = 0; index < mangaIdsInOrder.length; index++) {
        final updated =
            await (_db.update(_db.libraryEntries)
                  ..where((t) => t.mangaId.equals(mangaIdsInOrder[index])))
                .write(LibraryEntriesCompanion(sortOrder: Value(index)));
        if (updated == 0) {
          // Throwing inside the transaction rolls back every earlier write.
          throw EntityNotFoundException(
            'library entry',
            mangaIdsInOrder[index],
          );
        }
      }
    });
  }

  @override
  Future<LibraryItem?> find(String mangaId) async {
    final query = _baseQuery()
      ..where(_db.libraryEntries.mangaId.equals(mangaId));
    final row = await query.getSingleOrNull();
    return row == null ? null : _itemFrom(row);
  }

  @override
  Future<LibraryItem> add(LibraryAddition addition) {
    if (addition.title.trim().isEmpty) {
      throw ArgumentError.value(addition.title, 'title', 'must not be empty');
    }

    return _db.transaction(() async {
      final now = clock.now();

      final existing =
          await (_db.select(_db.mangaSources)..where(
                (t) =>
                    t.sourceId.equals(addition.sourceId) &
                    t.sourceMangaKey.equals(addition.sourceMangaKey),
              ))
              .getSingleOrNull();
      if (existing != null) {
        throw LibraryEntryExistsException(existing.mangaId);
      }

      final source = await (_db.select(
        _db.sources,
      )..where((t) => t.id.equals(addition.sourceId))).getSingleOrNull();
      if (source == null) {
        throw EntityNotFoundException('source', addition.sourceId);
      }

      final mangaId = ids.generate();
      final mangaSourceId = ids.generate();

      final manga = Manga(
        id: mangaId,
        title: addition.title,
        altTitles: addition.altTitles,
        description: addition.description,
        author: addition.author,
        artist: addition.artist,
        genres: addition.genres,
        status: addition.mangaStatus,
        year: addition.year,
        coverPath: addition.coverPath,
        coverUrl: addition.coverUrl,
        coverColor: addition.coverColor,
        createdAt: now,
        updatedAt: now,
      );

      final mangaSource = MangaSource(
        id: mangaSourceId,
        mangaId: mangaId,
        sourceId: addition.sourceId,
        sourceMangaKey: addition.sourceMangaKey,
        sourceUrl: addition.sourceUrl,
        sourceTitle: addition.sourceTitle,
        chapterCount: addition.chapters.length,
        lastSyncedAt: now,
      );

      final entry = LibraryEntry(
        mangaId: mangaId,
        status: addition.libraryStatus,
        isFavorite: addition.isFavorite,
        notes: addition.notes,
        addedAt: now,
      );

      await _db.into(_db.manga).insert(manga.toCompanion());
      await _db.into(_db.mangaSources).insert(mangaSource.toCompanion());

      // Shared with linkSource and upsertChapters. It also validates duplicate
      // chapter keys and refreshes chapter_count/latest_chapter_number.
      await _writer.write(mangaSourceId, addition.chapters);

      await _db.into(_db.libraryEntries).insert(entry.toCompanion());

      return LibraryItem(manga: manga, entry: entry);
    });
  }

  @override
  Future<MangaSource> linkSource(SourceLinkAddition addition) {
    if (addition.sourceMangaKey.trim().isEmpty) {
      throw ArgumentError.value(
        addition.sourceMangaKey,
        'sourceMangaKey',
        'must not be empty',
      );
    }

    return _db.transaction(() async {
      final manga = await (_db.select(
        _db.manga,
      )..where((t) => t.id.equals(addition.mangaId))).getSingleOrNull();
      if (manga == null) {
        throw EntityNotFoundException('manga', addition.mangaId);
      }

      final source = await (_db.select(
        _db.sources,
      )..where((t) => t.id.equals(addition.sourceId))).getSingleOrNull();
      if (source == null) {
        throw EntityNotFoundException('source', addition.sourceId);
      }

      final existing =
          await (_db.select(_db.mangaSources)..where(
                (t) =>
                    t.sourceId.equals(addition.sourceId) &
                    t.sourceMangaKey.equals(addition.sourceMangaKey),
              ))
              .getSingleOrNull();
      if (existing != null) {
        if (existing.mangaId != addition.mangaId) {
          throw LibraryEntryExistsException(existing.mangaId);
        }
        // Same title and key: linking twice is idempotent. Refresh the link's
        // own metadata and re-run the shared chapter writer so a re-link can
        // also repair a partially fetched chapter list. It never creates a
        // second source record.
        await (_db.update(
          _db.mangaSources,
        )..where((t) => t.id.equals(existing.id))).write(
          MangaSourcesCompanion(
            sourceUrl: Value(addition.sourceUrl),
            sourceTitle: Value(addition.sourceTitle),
          ),
        );
        await _writer.write(existing.id, addition.chapters);

        return (await (_db.select(
          _db.mangaSources,
        )..where((t) => t.id.equals(existing.id))).getSingle()).toEntity();
      }

      final now = clock.now();
      final mangaSource = MangaSource(
        id: ids.generate(),
        mangaId: addition.mangaId,
        sourceId: addition.sourceId,
        sourceMangaKey: addition.sourceMangaKey,
        sourceUrl: addition.sourceUrl,
        sourceTitle: addition.sourceTitle,
        lastSyncedAt: now,
      );

      await _db.into(_db.mangaSources).insert(mangaSource.toCompanion());
      await _writer.write(mangaSource.id, addition.chapters);

      return (await (_db.select(
        _db.mangaSources,
      )..where((t) => t.id.equals(mangaSource.id))).getSingle()).toEntity();
    });
  }

  @override
  Future<void> unlinkSource(String mangaSourceId) async {
    await _db.transaction(() async {
      // The schema cascades chapters, chapter_state, bookmarks and pages. The
      // title, its library entry and its other source records stay untouched.
      final deleted = await (_db.delete(
        _db.mangaSources,
      )..where((t) => t.id.equals(mangaSourceId))).go();
      if (deleted == 0) {
        throw EntityNotFoundException('manga source', mangaSourceId);
      }
    });
  }

  @override
  Future<void> updateStatus(String mangaId, LibraryStatus status) =>
      _writeEntry(
        mangaId,
        LibraryEntriesCompanion(status: Value(status.storageValue)),
      );

  @override
  Future<void> setFavorite(String mangaId, {required bool isFavorite}) =>
      _writeEntry(
        mangaId,
        LibraryEntriesCompanion(isFavorite: Value(isFavorite)),
      );

  @override
  Future<void> setSortOrder(String mangaId, int? sortOrder) => _writeEntry(
    mangaId,
    LibraryEntriesCompanion(sortOrder: Value(sortOrder)),
  );

  @override
  Future<void> setNotes(String mangaId, String? notes) =>
      _writeEntry(mangaId, LibraryEntriesCompanion(notes: Value(notes)));

  @override
  Future<void> remove(String mangaId) async {
    final coverPath = await _db.transaction(() async {
      final row = await (_db.select(
        _db.manga,
      )..where((t) => t.id.equals(mangaId))).getSingleOrNull();
      if (row == null) {
        return null;
      }

      await (_db.delete(_db.manga)..where((t) => t.id.equals(mangaId))).go();
      return row.coverPath;
    });

    await deleteCoverFileIfUnreferenced(_db, coverPath);
  }

  JoinedSelectStatement<HasResultSet, dynamic> _baseQuery() =>
      _db.select(_db.libraryEntries).join([
        innerJoin(
          _db.manga,
          _db.manga.id.equalsExp(_db.libraryEntries.mangaId),
        ),
      ]);

  List<OrderingTerm> _orderFor(LibrarySort sort) {
    final entries = _db.libraryEntries;
    final mangaId = _db.manga.id;
    switch (sort) {
      case LibrarySort.title:
        // Sorted in Dart: `normalizeTitle` has no SQL equivalent.
        return const <OrderingTerm>[];
      case LibrarySort.recentlyAdded:
        return <OrderingTerm>[
          OrderingTerm(expression: entries.addedAt, mode: OrderingMode.desc),
          OrderingTerm(expression: mangaId),
        ];
      case LibrarySort.recentlyRead:
        return <OrderingTerm>[
          OrderingTerm(
            expression: entries.lastReadAt,
            mode: OrderingMode.desc,
            nulls: NullsOrder.last,
          ),
          OrderingTerm(expression: entries.addedAt, mode: OrderingMode.desc),
          OrderingTerm(expression: mangaId),
        ];
      case LibrarySort.manual:
        return <OrderingTerm>[
          OrderingTerm(expression: entries.sortOrder, nulls: NullsOrder.last),
          OrderingTerm(expression: entries.addedAt, mode: OrderingMode.desc),
          OrderingTerm(expression: mangaId),
        ];
    }
  }

  List<LibraryItem> _sortedByTitle(List<LibraryItem> items) {
    final sorted = <LibraryItem>[...items];
    sorted.sort((a, b) {
      final byTitle = normalizeTitle(a.manga.title)
          .compareTo(normalizeTitle(b.manga.title));
      return byTitle != 0 ? byTitle : a.manga.id.compareTo(b.manga.id);
    });
    return sorted;
  }

  List<LibraryItem> _toItems(List<TypedResult> rows) => <LibraryItem>[
    for (final row in rows) _itemFrom(row),
  ];

  LibraryItem _itemFrom(TypedResult row) => LibraryItem(
    manga: row.readTable(_db.manga).toEntity(),
    entry: row.readTable(_db.libraryEntries).toEntity(),
  );

  Future<void> _writeEntry(
    String mangaId,
    LibraryEntriesCompanion companion,
  ) async {
    final updated = await (_db.update(
      _db.libraryEntries,
    )..where((t) => t.mangaId.equals(mangaId))).write(companion);
    if (updated == 0) {
      throw EntityNotFoundException('library entry', mangaId);
    }
  }
}
