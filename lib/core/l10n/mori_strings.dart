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
}
