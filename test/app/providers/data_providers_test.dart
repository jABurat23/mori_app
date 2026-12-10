import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderException;
import 'package:flutter_test/flutter_test.dart';
import 'package:mori/app/providers/data_providers.dart';
import 'package:mori/core/database/connection.dart';
import 'package:mori/core/utilities/clock.dart';
import 'package:mori/core/utilities/id_generator.dart';
import 'package:mori/domain/repositories/bookmark_repository.dart';
import 'package:mori/domain/repositories/chapter_repository.dart';
import 'package:mori/domain/repositories/fetch_cache_repository.dart';
import 'package:mori/domain/repositories/history_repository.dart';
import 'package:mori/domain/repositories/library_repository.dart';
import 'package:mori/domain/repositories/manga_merge_repository.dart';
import 'package:mori/domain/repositories/source_repository.dart';

import '../../support/repository_support.dart';

void main() {
  test('every repository provider resolves from the overrides', () {
    final db = createTestDatabase();
    final root = Directory.systemTemp.createTempSync('mori_providers_');
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        dataPathsProvider.overrideWithValue(DataPaths(root)),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(db.close);
    addTearDown(() {
      if (root.existsSync()) {
        root.deleteSync(recursive: true);
      }
    });

    expect(container.read(libraryRepositoryProvider), isA<LibraryRepository>());
    expect(container.read(chapterRepositoryProvider), isA<ChapterRepository>());
    expect(container.read(sourceRepositoryProvider), isA<SourceRepository>());
    expect(
      container.read(mergeRepositoryProvider),
      isA<MangaMergeRepository>(),
    );
    expect(
      container.read(bookmarkRepositoryProvider),
      isA<BookmarkRepository>(),
    );
    expect(container.read(historyRepositoryProvider), isA<HistoryRepository>());
    expect(
      container.read(fetchCacheRepositoryProvider),
      isA<FetchCacheRepository>(),
    );
    expect(container.read(clockProvider), isA<SystemClock>());
    expect(container.read(idGeneratorProvider), isA<UuidV7Generator>());
  });

  test('appDatabaseProvider refuses to guess a database', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(
      () => container.read(appDatabaseProvider),
      throwsA(
        isA<ProviderException>()
            .having((error) => error.exception, 'exception', isA<StateError>())
            .having(
              (error) => (error.exception as StateError).message,
              'message',
              contains('appDatabaseProvider'),
            ),
      ),
    );
  });

  test('dataPathsProvider refuses to guess a data root', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(
      () => container.read(dataPathsProvider),
      throwsA(
        isA<ProviderException>()
            .having((error) => error.exception, 'exception', isA<StateError>())
            .having(
              (error) => (error.exception as StateError).message,
              'message',
              contains('dataPathsProvider'),
            ),
      ),
    );
  });
}
