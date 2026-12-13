import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';

import '../../shared/widgets/mori_page.dart';
import '../theme/mori_colors.dart';
import '../theme/spacing.dart';
import 'mori_destination.dart';
import 'shell_providers.dart';
import 'sidebar/mori_sidebar.dart';
import 'sidebar_controller.dart';
import 'title_bar/mori_title_bar.dart';

/// The application frame: title bar, sidebar, and the routed section.
///
/// The reader deliberately lives outside this widget — `docs/DESIGN.md` §7 says it
/// renders with no chrome at all — so it will be a sibling route of the shell, not a
/// branch inside it.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  /// `Ctrl+1..5`, in [MoriDestination.primary] order.
  static const List<LogicalKeyboardKey> _numberKeys = <LogicalKeyboardKey>[
    LogicalKeyboardKey.digit1,
    LogicalKeyboardKey.digit2,
    LogicalKeyboardKey.digit3,
    LogicalKeyboardKey.digit4,
    LogicalKeyboardKey.digit5,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = Theme.of(context).mori;
    final material = ref.watch(windowMaterialProvider);

    // `DESIGN.md` §3.4: below 1200 logical pixels the sidebar force-collapses, whatever
    // the user asked for. At 150% scaling that is the difference between a usable grid
    // and a 2-column strip.
    final autoCollapsed =
        MediaQuery.sizeOf(context).width < MoriSpacing.sidebarAutoCollapseBelow;
    final expanded = ref.watch(sidebarExpandedProvider) && !autoCollapsed;

    final selectedIndex = navigationShell.currentIndex;

    void select(int index) {
      navigationShell.goBranch(
        index,
        // Tapping the current destination returns it to its root, which is the
        // behaviour people expect from a desktop sidebar.
        initialLocation: index == navigationShell.currentIndex,
      );
    }

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyB, control: true): () {
          if (!autoCollapsed) {
            ref.read(sidebarExpandedProvider.notifier).toggle();
          }
        },
        const SingleActivator(LogicalKeyboardKey.comma, control: true): () =>
            select(MoriDestination.values.indexOf(MoriDestination.secondary)),
        for (final (index, _) in MoriDestination.primary.indexed)
          SingleActivator(_numberKeys[index], control: true): () =>
              select(index),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          // Mica shows through wherever the chrome is transparent. When the compositor
          // cannot paint it the whole window is opaque, which is the documented
          // Windows 10 fallback.
          backgroundColor: material.isTranslucent
              ? Colors.transparent
              : colors.surface,
          body: DragToResizeArea(
            resizeEdgeSize: 6,
            // Visual language v2 unification: the sidebar runs from the very
            // top of the window (wordmark inside it), the content reserves a
            // 40px strip at its top, and the window controls overlay that
            // strip at the top right. The strip is transparent over Mica and
            // solid `surface` otherwise; the content below it stays opaque.
            child: Stack(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    MoriSidebar(
                      expanded: expanded,
                      canToggle: !autoCollapsed,
                      selectedIndex: selectedIndex,
                      onSelect: select,
                      onToggle: () =>
                          ref.read(sidebarExpandedProvider.notifier).toggle(),
                    ),
                    Expanded(
                      child: Column(
                        children: <Widget>[
                          const SizedBox(height: MoriSpacing.titleBarHeight),
                          Expanded(
                            // Content is always opaque — translucent content is the
                            // fastest way to destroy text contrast (`DESIGN.md` §5.2).
                            child: ClipRect(
                              child: ColoredBox(
                                color: colors.surface,
                                child: navigationShell,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Positioned(
                  left: expanded
                      ? MoriSpacing.sidebarExpanded
                      : MoriSpacing.sidebarCollapsed,
                  right: 0,
                  top: 0,
                  height: MoriSpacing.titleBarHeight,
                  child: const MoriTitleBar(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A section that has a route but no product UI yet.
///
/// One shared widget rather than four near-identical feature folders: `AGENTS.md` §4
/// forbids scaffolding directories before they hold code. Each section replaces its
/// [PendingSection] with a real screen as it is built.
class PendingSection extends StatelessWidget {
  const PendingSection({
    super.key,
    required this.title,
    required this.icon,
    required this.emptyTitle,
    required this.emptyMessage,
  });

  final String title;
  final IconData icon;
  final String emptyTitle;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    return MoriPage(
      title: title,
      child: MoriEmptyState(
        icon: icon,
        title: emptyTitle,
        message: emptyMessage,
      ),
    );
  }
}
