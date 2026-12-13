import 'package:material_ui/material_ui.dart';

/// Spacing scale. Base unit is 4 logical pixels.
///
/// Only these values are legal. A number that is not on the scale is a bug.
/// See `docs/DESIGN.md` §3.3.
abstract final class MoriSpacing {
  static const double xxs = 4;
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 40;
  static const double huge = 48;
  static const double giant = 64;

  /// Content gutters from `docs/DESIGN.md` §3.4, tightened to the Visual
  /// language v2 page side padding in v0.8.0. [MoriPageHeader] and every
  /// screen's content share this left edge — that is the alignment contract.
  static const double contentHorizontal = 28;
  static const double contentVertical = 28;

  /// Page side padding (v2): the one left edge for headers and content.
  static const double pageSide = 28;

  /// Minimum height of the shared page header row (v2).
  static const double pageHeaderHeight = 52;

  /// Vertical rhythm between page sections (v2).
  static const double sectionGap = 20;

  static const EdgeInsets contentPadding = EdgeInsets.symmetric(
    horizontal: contentHorizontal,
    vertical: contentVertical,
  );

  static const EdgeInsets cardPadding = EdgeInsets.all(md);
  static const EdgeInsets dialogPadding = EdgeInsets.all(xl);

  /// Layout constants that are not spacing but belong to the shell geometry.
  static const double titleBarHeight = 40;
  static const double sidebarExpanded = 240;
  static const double sidebarCollapsed = 68;
  static const double gridGap = 20;

  /// Width of one window caption button. Close to the Windows 11 default of 46, rounded
  /// onto the 4px grid.
  static const double captionButtonWidth = 48;

  /// Below this logical width the sidebar force-collapses.
  static const double sidebarAutoCollapseBelow = 1200;

  /// Minimum window size. See `docs/DESIGN.md` §3.4.
  static const Size minimumWindowSize = Size(1100, 680);
  static const Size designWindowSize = Size(1440, 900);
}
