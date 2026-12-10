import '../../domain/enums/library_status.dart';
import '../../domain/enums/manga_source_status.dart';

/// Every user-visible string in MORI.
///
/// `AGENTS.md` §5 requires string literals to resolve through a single lookup from day
/// one, so that adding a second locale later does not touch every widget. This class is
/// that lookup point.
///
/// It is deliberately a plain constants class rather than ARB-backed `gen_l10n`:
/// MORI ships English only, and wiring `AppLocalizations` through every widget and test
/// buys nothing until there is a second locale to prove the seam works. When that day
/// comes, the members here move into an ARB file and the call sites change from
/// `MoriStrings.x` to `context.l10n.x` — one mechanical pass, because no literal is
/// stored anywhere else.

abstract final class MoriStrings {
  static const String appName = 'MORI';
  static const String tagline = 'Your library. Your pace.';

  // ── Window chrome ────────────────────────────────────────────────────────
  static const String minimizeWindow = 'Minimize';
  static const String maximizeWindow = 'Maximize';
  static const String restoreWindow = 'Restore';
  static const String closeWindow = 'Close';

  // ── Sidebar ──────────────────────────────────────────────────────────────
  static const String home = 'Home';
  static const String library = 'Library';
  static const String browse = 'Browse';
  static const String updates = 'Updates';
  static const String history = 'History';
  static const String settings = 'Settings';

  static const String collapseSidebar = 'Collapse sidebar';
  static const String expandSidebar = 'Expand sidebar';
  static const String sidebarLocked = 'Sidebar stays collapsed below 1200px';

  // ── Empty states ─────────────────────────────────────────────────────────
  static const String libraryEmptySubtitle = 'No titles yet';
  static const String libraryEmptyTitle = 'Your library is empty';
  static const String libraryEmptyMessage =
      'Add a folder of CBZ files, or pull a title from MangaDex. '
      'Everything stays on this machine.';
  static const String libraryEmptyBrowseMessage =
      'Titles you add from Browse appear here.';
  static const String homeEmptyTitle = 'Nothing to continue';
  static const String homeEmptyMessage =
      'Once you start reading, the chapter you left will wait for you here.';

  static const String browsePendingTitle = 'Browse is not built yet';
  static const String browsePendingMessage =
      'Source browsing arrives with the Local Files and MangaDex adapters.';
  static const String updatesPendingTitle = 'Updates are not built yet';
  static const String updatesPendingMessage =
      'New chapters from your sources will collect here.';
  static const String historyPendingTitle = 'No reading history yet';
  static const String historyPendingMessage =
      'Chapters you open are recorded locally and listed here, newest first.';
  static const String settingsPendingTitle = 'Settings are not built yet';
  static const String settingsPendingMessage =
      'Appearance, reading, and source settings arrive with the settings table.';

  // ── Startup failure ──────────────────────────────────────────────────────
  static const String startupFailureTitle = 'MORI could not start';
  static const String startupDatabaseTooNewMessage =
      'This library was created by a newer version of MORI. '
      'Update MORI to open it. Your data has not been changed.';
  static const String startupCannotOpenMessage =
      'MORI could not open its library. Your data has not been changed. '
      'Details were written to the log.';
  static const String startupDatabasePathLabel = 'Database file';
  static const String copyPath = 'Copy path';
  static const String quit = 'Quit';

  // ── Library ────────────────────────────────────────────────────────────
  static const String readerNotAvailable = 'The reader is not available yet.';
  static const String searchLibrary = 'Search library';
  static const String sortByRecentlyRead = 'Sort: Recently read';
  static const String sortTitle = 'Title A–Z';
  static const String sortRecentlyAdded = 'Recently added';
  static const String sortRecentlyRead = 'Recently read';
  static const String continueReading = 'Continue reading';
  static const String nothingOnThisShelf = 'Nothing on this shelf yet.';
  static const String noTitlesMatch = 'No titles match';
  static const String noChaptersYet = 'This title has no chapters yet.';
  static const String removeFromLibrary = 'Remove from library…';
  static const String removeConfirmTitle =
      'Remove “{title}” from your library?';
  static const String removeConfirmBody =
      'This erases its chapters, your reading progress and your bookmarks. '
      'This cannot be undone.';
  static const String removedFromLibrary = 'Removed “{title}”';
  static const String unlink = 'Unlink {source} from “{title}”?';
  static const String unlinkConfirmBody =
      'This erases {n} chapters, your progress and bookmarks for this source. '
      'Other sources are not affected.';
  static const String unlinkedSource = 'Unlinked {source}';
  static const String sources = 'Sources…';
  static const String addToFavourites = 'Add to favourites';
  static const String removeFromFavourites = 'Remove from favourites';
  static const String moveToShelf = 'Move to shelf >';
  static const String continueReadingAction = 'Continue reading';
  static const String tryAgain = 'Try again';
  static const String cancel = 'Cancel';
  static const String confirm = 'Remove';
  static const String actionFailed = 'That action could not be completed.';
  static const String moveToShelfTitle = 'Move to shelf';
  static const String sourcesTitle = 'Sources';
  static const String unlinkAction = 'Unlink…';
  static const String chapters = '{n} chapters';
  static const String unread = '{n} unread';
  static const String percentRead = '{n}% read';
  static const String readingTab = 'Reading';
  static const String planToReadTab = 'Plan to read';
  static const String completedTab = 'Completed';
  static const String onHoldTab = 'On hold';
  static const String droppedTab = 'Dropped';
  static const String favouritesTab = 'Favourites';
  static const String sourceStatusOk = 'OK';
  static const String sourceStatusStale = 'Stale';
  static const String sourceStatusUnavailable = 'Unavailable';
  static const String sortPrefix = 'Sort: ';
  static const String searchResultsHeading = '{n} results for “{query}”';
  static const String nothingToResume = 'Nothing to resume.';
  static const String goToBrowse = 'Go to Browse';
  static const String continueReadingHeading = 'Continue reading';
  static const String searchClearTooltip = 'Clear search';
  static const String sortLibraryTooltip = 'Sort library';
  static const String shelfEmptyMessage =
      'Change shelf or add a title to see it here.';
  static const String searchEmptyHint =
      'Try a different title, author or alt title.';

  static String libraryStatusLabel(LibraryStatus status) => switch (status) {
    LibraryStatus.reading => 'Reading',
    LibraryStatus.completed => 'Completed',
    LibraryStatus.onHold => 'On hold',
    LibraryStatus.planToRead => 'Plan to read',
    LibraryStatus.dropped => 'Dropped',
  };

  static String sourceStatusLabel(MangaSourceStatus status) => switch (status) {
    MangaSourceStatus.ok => sourceStatusOk,
    MangaSourceStatus.stale => sourceStatusStale,
    MangaSourceStatus.unavailable => sourceStatusUnavailable,
  };
}
