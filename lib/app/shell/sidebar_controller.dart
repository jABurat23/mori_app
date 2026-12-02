import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the user wants the sidebar wide.
///
/// This is the *preference*, not the rendered width. The shell combines it with the
/// window width, because `docs/DESIGN.md` §3.4 force-collapses the sidebar below 1200
/// logical pixels regardless of what the user asked for — at 150% display scaling a
/// 240px sidebar would leave too little room for a grid.
class SidebarController extends Notifier<bool> {
  @override
  bool build() => true;

  void toggle() => state = !state;

  void setExpanded(bool value) => state = value;
}

final sidebarExpandedProvider = NotifierProvider<SidebarController, bool>(
  SidebarController.new,
);
