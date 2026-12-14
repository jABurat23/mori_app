import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/mori_colors.dart';
import '../../../../app/theme/mori_shape.dart';
import '../../../../app/theme/motion.dart';
import '../../../../app/theme/radii.dart';
import '../../../../app/theme/spacing.dart';
import '../../../../core/l10n/mori_strings.dart';
import '../../../../domain/enums/library_status.dart';
import '../../../../domain/read_models/continue_entry.dart';
import '../../../../domain/read_models/library_card_stats.dart';
import '../../../../domain/read_models/library_item.dart';
import '../../../../shared/icons/mori_icons.dart';
import '../../../../shared/widgets/mori_focus_ring.dart';
import 'library_cover.dart';

/// What the library context menu asks the screen to do.
enum LibraryCardAction {
  continueReading,
  moveToShelf,
  toggleFavourite,
  sources,
  removeFromLibrary,
}

/// One grid card: cover with badges and progress, title below.
///
/// The whole card is the hit area, focusable and activated with Enter/Space.
/// Right-click, the Menu key and Shift+F10 open the same context menu.
class LibraryCard extends StatefulWidget {
  const LibraryCard({
    super.key,
    required this.item,
    this.stats,
    this.continueEntry,
    required this.onOpen,
    required this.onMenuAction,
  });

  final LibraryItem item;
  final LibraryCardStats? stats;
  final ContinueEntry? continueEntry;
  final VoidCallback onOpen;
  final void Function(
    BuildContext context,
    LibraryItem item,
    LibraryCardAction action, [
    LibraryStatus? status,
  ])
  onMenuAction;

  @override
  State<LibraryCard> createState() => _LibraryCardState();
}

class _LibraryCardState extends State<LibraryCard> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focusVisible = false;
  final FocusNode _focusNode = FocusNode();
  final MenuController _menuController = MenuController();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  LibraryCardStats get _stats =>
      widget.stats ??
      LibraryCardStats(
        mangaId: widget.item.manga.id,
        totalChapters: 0,
        readChapters: 0,
      );

  /// v2 menu items: 32px high (inside the 30–34 band) on the menu radius.
  ButtonStyle get _menuItemStyle => ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(176, 32)),
    shape: WidgetStatePropertyAll(MoriShape.menu()),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: MoriSpacing.sm),
    ),
    textStyle: WidgetStatePropertyAll(Theme.of(context).textTheme.bodySmall),
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;
    final item = widget.item;
    final stats = _stats;
    final percent = (stats.fractionRead * 100).round();

    final semanticsLabel = [
      item.manga.title,
      '${stats.unreadChapters} unread chapters',
      '${stats.totalChapters == 0 ? 0 : percent} percent read',
      if (item.entry.isFavorite) 'favourite',
    ].join(', ');

    return Semantics(
      label: semanticsLabel,
      child: Stack(
        children: <Widget>[
          Positioned(
            top: 0,
            left: 0,
            child: MenuAnchor(
              controller: _menuController,
              childFocusNode: _focusNode,
              style: MenuStyle(
                shape: WidgetStatePropertyAll(
                  MoriShape.menu(side: BorderSide(color: colors.border)),
                ),
                elevation: const WidgetStatePropertyAll(8),
                backgroundColor: WidgetStatePropertyAll(colors.surfaceRaised),
                padding: const WidgetStatePropertyAll(
                  EdgeInsets.all(MoriSpacing.xxs),
                ),
              ),
              builder: (context, controller, child) =>
                  child ?? const SizedBox.shrink(),
              menuChildren: <Widget>[
                MenuItemButton(
                  style: _menuItemStyle,
                  onPressed:
                      stats.unreadChapters > 0 || widget.continueEntry != null
                      ? () => widget.onMenuAction(
                          context,
                          item,
                          LibraryCardAction.continueReading,
                        )
                      : null,
                  child: Text(MoriStrings.continueReadingAction),
                ),
                SubmenuButton(
                  style: _menuItemStyle,
                  menuChildren: <Widget>[
                    for (final status in LibraryStatus.values)
                      if (status != item.entry.status)
                        MenuItemButton(
                          style: _menuItemStyle,
                          onPressed: () => widget.onMenuAction(
                            context,
                            item,
                            LibraryCardAction.moveToShelf,
                            status,
                          ),
                          child: Text(MoriStrings.libraryStatusLabel(status)),
                        ),
                  ],
                  child: Text(MoriStrings.moveToShelf),
                ),
                MenuItemButton(
                  style: _menuItemStyle,
                  onPressed: () => widget.onMenuAction(
                    context,
                    item,
                    LibraryCardAction.toggleFavourite,
                  ),
                  child: Text(
                    item.entry.isFavorite
                        ? MoriStrings.removeFromFavourites
                        : MoriStrings.addToFavourites,
                  ),
                ),
                MenuItemButton(
                  style: _menuItemStyle,
                  onPressed: () => widget.onMenuAction(
                    context,
                    item,
                    LibraryCardAction.sources,
                  ),
                  child: Text(MoriStrings.sources),
                ),
                const Divider(height: 1),
                MenuItemButton(
                  style: _menuItemStyle,
                  onPressed: () => widget.onMenuAction(
                    context,
                    item,
                    LibraryCardAction.removeFromLibrary,
                  ),
                  child: Text(
                    MoriStrings.removeFromLibrary,
                    style: TextStyle(color: colors.danger),
                  ),
                ),
              ],
              child: const SizedBox(width: 1, height: 1),
            ),
          ),
          Focus(
            focusNode: _focusNode,
            onFocusChange: (hasFocus) =>
                setState(() => _focusVisible = hasFocus),
            onKeyEvent: _onKeyEvent,
            child: MouseRegion(
              onEnter: (_) => setState(() => _hovered = true),
              onExit: (_) => setState(() => _hovered = false),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  _focusNode.requestFocus();
                  widget.onOpen();
                },
                onTapDown: (_) => setState(() => _pressed = true),
                onTapUp: (_) => setState(() => _pressed = false),
                onTapCancel: () => setState(() => _pressed = false),
                onSecondaryTapDown: (_) => _menuController.open(),
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: MoriFocusRing(
                    visible: _focusVisible,
                    borderRadius: MoriRadii.coverAll,
                    // 0.8.1: cover (and title) visual left edge stays on the
                    // page gutter — compensate the ring reserve (4) plus the
                    // hover container's horizontal padding (3) below.
                    shiftLeft: MoriFocusRing.padding + 3,
                    child: AnimatedContainer(
                      duration: _pressed ? MoriMotion.press : MoriMotion.hover,
                      curve: Curves.easeOut,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 3,
                        vertical: 4,
                      ),
                      decoration: MoriShape.decoration(
                        color: _pressed
                            ? colors.surfaceSelected
                            : (_hovered
                                  ? colors.surfaceHover
                                  : Colors.transparent),
                        radius: MoriRadii.cover,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          AspectRatio(
                            aspectRatio: 120 / 170,
                            child: _CoverWithBadges(
                              item: item,
                              stats: stats,
                              radius: MoriRadii.cover,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Tooltip(
                            message: item.manga.title,
                            child: Text(
                              item.manga.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.w500,
                                    color: colors.onSurface,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.space) {
      widget.onOpen();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.escape &&
        _menuController.isOpen) {
      _menuController.close();
      return KeyEventResult.handled;
    }
    if ((event.logicalKey == LogicalKeyboardKey.f10 &&
            HardwareKeyboard.instance.isShiftPressed) ||
        event.logicalKey == LogicalKeyboardKey.contextMenu) {
      _menuController.open();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }
}

class _CoverWithBadges extends StatelessWidget {
  const _CoverWithBadges({
    required this.item,
    required this.stats,
    required this.radius,
  });

  final LibraryItem item;
  final LibraryCardStats stats;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;
    final unread = stats.unreadChapters;
    final showPill = unread > 0;
    final pillLabel = unread > 99 ? '99+' : '$unread';

    return Material(
      shape: MoriShape.cover(side: BorderSide(color: colors.border)),
      elevation: 2,
      shadowColor: colors.shadow.withValues(alpha: 0.16),
      color: colors.surfaceSunken,
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: LibraryCover(
              title: item.manga.title,
              coverPath: item.manga.coverPath,
              coverColor: item.manga.coverColor,
              radius: radius,
            ),
          ),
          if (item.entry.isFavorite)
            Positioned(
              left: 8,
              top: 8,
              child: Icon(
                MoriIcons.starFill,
                size: 14,
                color: colors.accent,
                semanticLabel: 'Favourite',
              ),
            ),
          if (showPill)
            Positioned(
              top: 8,
              right: 8,
              child: Container(
                height: 22,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                alignment: Alignment.center,
                decoration: MoriShape.decoration(
                  color: colors.accent,
                  radius: MoriRadii.pill,
                ),
                child: Text(
                  pillLabel,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: colors.onAccent,
                  ),
                ),
              ),
            ),
          if (stats.totalChapters > 0)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SizedBox(
                height: 4,
                child: LinearProgressIndicator(
                  value: stats.fractionRead,
                  minHeight: 4,
                  color: colors.accent,
                  backgroundColor: colors.surfaceSunken,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
