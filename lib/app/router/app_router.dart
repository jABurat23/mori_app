import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n/mori_strings.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/library/presentation/library_screen.dart';
import '../shell/app_shell.dart';
import '../shell/mori_destination.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>(
  debugLabel: 'root',
);

/// Application router.
///
/// One `StatefulShellBranch` per sidebar destination, so each section keeps its own
/// navigation stack — pushing a chapter from Library and then visiting History and
/// coming back must land where you left off.
///
/// The reader will be a top-level sibling route, not a branch: `docs/DESIGN.md` §7
/// requires it to render with no sidebar and no app chrome.
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: MoriDestination.home.path,
    routes: <RouteBase>[
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: <StatefulShellBranch>[
          for (final destination in MoriDestination.values)
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: destination.path,
                  name: destination.name,
                  builder: (context, state) => _screenFor(destination),
                ),
              ],
            ),
        ],
      ),
    ],
  );
});

Widget _screenFor(MoriDestination destination) => switch (destination) {
  MoriDestination.home => const HomeScreen(),
  MoriDestination.library => const LibraryScreen(),
  MoriDestination.browse => PendingSection(
    title: MoriStrings.browse,
    icon: MoriDestination.browse.icon,
    emptyTitle: MoriStrings.browsePendingTitle,
    emptyMessage: MoriStrings.browsePendingMessage,
  ),
  MoriDestination.updates => PendingSection(
    title: MoriStrings.updates,
    icon: MoriDestination.updates.icon,
    emptyTitle: MoriStrings.updatesPendingTitle,
    emptyMessage: MoriStrings.updatesPendingMessage,
  ),
  MoriDestination.history => PendingSection(
    title: MoriStrings.history,
    icon: MoriDestination.history.icon,
    emptyTitle: MoriStrings.historyPendingTitle,
    emptyMessage: MoriStrings.historyPendingMessage,
  ),
  MoriDestination.settings => PendingSection(
    title: MoriStrings.settings,
    icon: MoriDestination.settings.icon,
    emptyTitle: MoriStrings.settingsPendingTitle,
    emptyMessage: MoriStrings.settingsPendingMessage,
  ),
};
