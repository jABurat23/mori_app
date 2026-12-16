import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/database/connection.dart';
import '../../core/utilities/clock.dart';
import '../../core/utilities/id_generator.dart';
import '../../data/local/local_library_service.dart';
import '../../data/repositories/drift_bookmark_repository.dart';
import '../../data/repositories/drift_chapter_repository.dart';
import '../../data/repositories/drift_fetch_cache_repository.dart';
import '../../data/repositories/drift_history_repository.dart';
import '../../data/repositories/drift_library_repository.dart';
import '../../data/repositories/drift_manga_merge_repository.dart';
import '../../data/repositories/drift_settings_repository.dart';
import '../../data/repositories/drift_source_repository.dart';
import '../../data/sources/local/local_page_loader.dart';
import '../../data/sources/local/local_source.dart';
import '../../domain/repositories/bookmark_repository.dart';
import '../../domain/repositories/chapter_repository.dart';
import '../../domain/repositories/fetch_cache_repository.dart';
import '../../domain/repositories/history_repository.dart';
import '../../domain/repositories/library_repository.dart';
import '../../domain/repositories/manga_merge_repository.dart';
import '../../domain/repositories/settings_repository.dart';
import '../../domain/repositories/source_repository.dart';

/// The open database, provided once by `bootstrap()`.
///
/// There is deliberately no lazy default: a repository built against a second
/// `AppDatabase` would write to a different file than the one the app opened.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  throw StateError(
    'appDatabaseProvider must be overridden at startup with the opened '
    'AppDatabase.',
  );
});

/// Every path under the data root. Also supplied by `bootstrap()`.
final dataPathsProvider = Provider<DataPaths>((ref) {
  throw StateError(
    'dataPathsProvider must be overridden at startup with the resolved '
    'DataPaths.',
  );
});

/// Production default: the real wall clock.
final clockProvider = Provider<Clock>((ref) => const SystemClock());

/// Production default: UUIDv7 ids that share the clock above.
final idGeneratorProvider = Provider<IdGenerator>((ref) {
  return UuidV7Generator(clock: ref.watch(clockProvider));
});

final libraryRepositoryProvider = Provider<LibraryRepository>((ref) {
  return DriftLibraryRepository(
    ref.watch(appDatabaseProvider),
    ids: ref.watch(idGeneratorProvider),
    clock: ref.watch(clockProvider),
  );
});

final chapterRepositoryProvider = Provider<ChapterRepository>((ref) {
  return DriftChapterRepository(
    ref.watch(appDatabaseProvider),
    ids: ref.watch(idGeneratorProvider),
    clock: ref.watch(clockProvider),
  );
});

final sourceRepositoryProvider = Provider<SourceRepository>((ref) {
  return DriftSourceRepository(
    ref.watch(appDatabaseProvider),
    clock: ref.watch(clockProvider),
  );
});

final mergeRepositoryProvider = Provider<MangaMergeRepository>((ref) {
  return DriftMangaMergeRepository(
    ref.watch(appDatabaseProvider),
    clock: ref.watch(clockProvider),
  );
});

final bookmarkRepositoryProvider = Provider<BookmarkRepository>((ref) {
  return DriftBookmarkRepository(
    ref.watch(appDatabaseProvider),
    ids: ref.watch(idGeneratorProvider),
    clock: ref.watch(clockProvider),
  );
});

final historyRepositoryProvider = Provider<HistoryRepository>((ref) {
  return DriftHistoryRepository(ref.watch(appDatabaseProvider));
});

final fetchCacheRepositoryProvider = Provider<FetchCacheRepository>((ref) {
  return DriftFetchCacheRepository(
    ref.watch(appDatabaseProvider),
    clock: ref.watch(clockProvider),
    cacheDirectory: ref.watch(dataPathsProvider).httpCache,
  );
});

final settingsRepositoryProvider = Provider<SettingsRepository>((ref) {
  return DriftSettingsRepository(
    ref.watch(appDatabaseProvider),
    clock: ref.watch(clockProvider),
  );
});

final localSourceProvider = Provider<LocalSource>((ref) {
  return LocalSource(settingsRepository: ref.watch(settingsRepositoryProvider));
});

final localLibraryServiceProvider = Provider<LocalLibraryService>((ref) {
  return LocalLibraryService(
    source: ref.watch(localSourceProvider),
    library: ref.watch(libraryRepositoryProvider),
    chapters: ref.watch(chapterRepositoryProvider),
    settings: ref.watch(settingsRepositoryProvider),
    sources: ref.watch(sourceRepositoryProvider),
    paths: ref.watch(dataPathsProvider),
    clock: ref.watch(clockProvider),
    ids: ref.watch(idGeneratorProvider),
  );
});

final localPageLoaderProvider = Provider<LocalPageLoader>((ref) {
  return LocalPageLoader(
    settingsRepository: ref.watch(settingsRepositoryProvider),
  );
});
