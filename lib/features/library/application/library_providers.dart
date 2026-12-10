import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers/data_providers.dart';
import '../../../core/l10n/mori_strings.dart';
import '../../../core/logging/app_logger.dart';
import '../../../domain/enums/library_sort.dart';
import '../../../domain/enums/library_status.dart';
import '../../../domain/read_models/continue_entry.dart';
import '../../../domain/read_models/library_card_stats.dart';
import '../../../domain/read_models/library_item.dart';

/// The six library shelves. `favourites` is not a shelf in the database; it is
/// every entry flagged favourite, which is why the count can differ from the
/// sum of the other five.
enum LibraryTab { reading, planToRead, completed, onHold, dropped, favourites }

/// The selected shelf. Not persisted: 0.6.0 has no preferences table, and a
/// tab that survived a restart would be a guess about what the user wanted.
class LibraryTabNotifier extends Notifier<LibraryTab> {
  @override
  LibraryTab build() => LibraryTab.reading;

  void select(LibraryTab tab) => state = tab;
}

final libraryTabProvider = NotifierProvider<LibraryTabNotifier, LibraryTab>(
  LibraryTabNotifier.new,
);

/// The grid order. The UI offers only these three; `LibrarySort.manual` exists
/// for the database but drag reordering is not built in 0.6.0.
class LibrarySortNotifier extends Notifier<LibrarySort> {
  @override
  LibrarySort build() => LibrarySort.recentlyRead;

  void select(LibrarySort sort) => state = sort;
}

final librarySortProvider = NotifierProvider<LibrarySortNotifier, LibrarySort>(
  LibrarySortNotifier.new,
);

/// Every library card, unfiltered. Shelves and favourites are filtered in Dart
/// so the tab counts are exact and one stream feeds the whole screen.
final libraryItemsProvider = StreamProvider<List<LibraryItem>>((ref) {
  return ref
      .watch(libraryRepositoryProvider)
      .watchLibrary(sort: ref.watch(librarySortProvider));
});

/// Counts per shelf, derived from the same unfiltered list so the badges and
/// the grid cannot disagree.
final libraryTabCountsProvider = Provider<Map<LibraryTab, int>>((ref) {
  final items = ref.watch(libraryItemsProvider).value;
  if (items == null) {
    return <LibraryTab, int>{};
  }
  return <LibraryTab, int>{
    LibraryTab.reading: items
        .where((item) => item.entry.status == LibraryStatus.reading)
        .length,
    LibraryTab.planToRead: items
        .where((item) => item.entry.status == LibraryStatus.planToRead)
        .length,
    LibraryTab.completed: items
        .where((item) => item.entry.status == LibraryStatus.completed)
        .length,
    LibraryTab.onHold: items
        .where((item) => item.entry.status == LibraryStatus.onHold)
        .length,
    LibraryTab.dropped: items
        .where((item) => item.entry.status == LibraryStatus.dropped)
        .length,
    LibraryTab.favourites: items.where((item) => item.entry.isFavorite).length,
  };
});

/// Chapter counts per title, for cover pills and progress bars.
final cardStatsProvider = StreamProvider<Map<String, LibraryCardStats>>((ref) {
  return ref.watch(libraryRepositoryProvider).watchCardStats();
});

/// One resume target per title, newest activity first.
final continueReadingProvider = StreamProvider<List<ContinueEntry>>((ref) {
  // 0.6.0 pins the rail to 20 even though the repository default is 20.
  // ignore: avoid_redundant_argument_values
  return ref.watch(historyRepositoryProvider).watchContinueReading(limit: 20);
});

/// The text in the search field. A [Notifier] rather than a provider of the
/// results so clearing the query is instant and returns the user to the shelf.
class LibrarySearchNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String query) => state = query;

  void clear() => state = '';
}

final librarySearchProvider = NotifierProvider<LibrarySearchNotifier, String>(
  LibrarySearchNotifier.new,
);

/// How long the search box waits before it asks the database. Injected so tests
/// can use fake time instead of waiting a quarter second.
final librarySearchDebounceProvider = Provider<Duration>(
  (ref) => const Duration(milliseconds: 250),
);

/// Ranked results for the current query, or an empty list while the query is
/// empty. The debounce lives in [build], so replacing the query cancels the
/// previous search instead of letting an older response overwrite a newer one.
class LibrarySearchResults extends AsyncNotifier<List<LibraryItem>> {
  @override
  Future<List<LibraryItem>> build() async {
    final query = ref.watch(librarySearchProvider).trim();
    if (query.isEmpty) {
      return const <LibraryItem>[];
    }
    final repository = ref.watch(libraryRepositoryProvider);
    final debounce = ref.watch(librarySearchDebounceProvider);
    return Future<List<LibraryItem>>.delayed(
      debounce,
      () => repository.search(query),
    );
  }
}

final librarySearchResultsProvider =
    AsyncNotifierProvider<LibrarySearchResults, List<LibraryItem>>(
      LibrarySearchResults.new,
    );

/// Opens a chapter. The interface exists so the reader can replace the default
/// without changing the library; until then it says so instead of doing nothing.
abstract interface class ReaderNavigator {
  void openChapter({
    required String mangaId,
    required String chapterId,
    int? pageIndex,
  });
}

/// Key for the app's messenger, used by the default navigator to explain itself.
final libraryScaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

class _UnavailableReaderNavigator implements ReaderNavigator {
  _UnavailableReaderNavigator(this._messenger);

  final GlobalKey<ScaffoldMessengerState> _messenger;

  @override
  void openChapter({
    required String mangaId,
    required String chapterId,
    int? pageIndex,
  }) {
    AppLogger.log.info('Reader navigation requested before the reader exists', {
      'mangaId': mangaId,
      'chapterId': chapterId,
      'pageIndex': pageIndex,
    });
    _messenger.currentState?.showSnackBar(
      const SnackBar(content: Text(MoriStrings.readerNotAvailable)),
    );
  }
}

final readerNavigatorProvider = Provider<ReaderNavigator>(
  (ref) => _UnavailableReaderNavigator(libraryScaffoldMessengerKey),
);
