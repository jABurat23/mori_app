import 'package:material_ui/material_ui.dart';

import '../../core/l10n/mori_strings.dart';
import '../../shared/icons/mori_icons.dart';

/// The sidebar's destinations, in `Ctrl+1..5` order.
///
/// `docs/DESIGN.md` §9 fixes the set and the accelerators. The reader is deliberately
/// not a destination: it renders outside the shell, without a sidebar.
///
/// [icon] and [selectedIcon] differ in Phosphor weight rather than colour alone, so the
/// selected state survives greyscale and colour-blindness — `DESIGN.md` §10 forbids
/// encoding meaning by colour only.
enum MoriDestination {
  home(
    path: '/home',
    label: MoriStrings.home,
    icon: MoriIcons.home,
    selectedIcon: MoriIcons.homeFill,
    shortcut: 'Ctrl+1',
  ),
  library(
    path: '/library',
    label: MoriStrings.library,
    icon: MoriIcons.library,
    selectedIcon: MoriIcons.libraryFill,
    shortcut: 'Ctrl+2',
  ),
  browse(
    path: '/browse',
    label: MoriStrings.browse,
    icon: MoriIcons.browse,
    selectedIcon: MoriIcons.browseFill,
    shortcut: 'Ctrl+3',
  ),
  updates(
    path: '/updates',
    label: MoriStrings.updates,
    icon: MoriIcons.updates,
    selectedIcon: MoriIcons.updatesFill,
    shortcut: 'Ctrl+4',
  ),
  history(
    path: '/history',
    label: MoriStrings.history,
    icon: MoriIcons.history,
    selectedIcon: MoriIcons.historyFill,
    shortcut: 'Ctrl+5',
  ),
  settings(
    path: '/settings',
    label: MoriStrings.settings,
    icon: MoriIcons.settings,
    selectedIcon: MoriIcons.settingsFill,
    shortcut: 'Ctrl+,',
  );

  const MoriDestination({
    required this.path,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.shortcut,
  });

  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String shortcut;

  /// Everything above the flexible gap in the sidebar.
  static const List<MoriDestination> primary = <MoriDestination>[
    home,
    library,
    browse,
    updates,
    history,
  ];

  /// Pinned to the bottom, below the gap.
  static const MoriDestination secondary = settings;
}
