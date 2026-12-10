import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers/data_providers.dart';
import '../../../app/shell/mori_destination.dart';
import '../../../app/theme/mori_colors.dart';
import '../../../core/l10n/mori_strings.dart';
import '../../../core/logging/app_logger.dart';
import '../../../domain/enums/library_sort.dart';
import '../../../domain/enums/library_status.dart';
import '../../../domain/read_models/continue_entry.dart';
import '../../../domain/read_models/library_card_stats.dart';
import '../../../domain/read_models/library_item.dart';
import '../../../shared/widgets/mori_button.dart';
import '../../../shared/widgets/mori_focus_ring.dart';
import '../../../shared/widgets/mori_page.dart';
import '../application/library_providers.dart';
import 'library_dialogs.dart';
import 'widgets/continue_reading_card.dart';
import 'widgets/library_card.dart';

/// The library screen (layout B).
///
/// One unfiltered stream feeds the grid, the shelf counts and the Continue
/// Reading row; shelves and favourites are filtered in Dart so the counts stay
/// exact. Search replaces the shelf view with ranked results and ignores both
/// the tab and the sort while a query is active.
class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final List<FocusNode> _tabFocusNodes = List.generate(
    LibraryTab.values.length,
    (_) => FocusNode(),
  );

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    for (final node in _tabFocusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _onSearchChanged(String value) {
    ref.read(librarySearchProvider.notifier).setQuery(value);
  }

  void _clearSearch() {
    _searchController.clear();
    ref.read(librarySearchProvider.notifier).clear();
  }

  void _retry() {
    ref.invalidate(libraryItemsProvider);
    ref.invalidate(cardStatsProvider);
    ref.invalidate(continueReadingProvider);
    ref.invalidate(librarySearchResultsProvider);
  }

  List<LibraryItem> _filter(List<LibraryItem> items, LibraryTab tab) {
    if (tab == LibraryTab.favourites) {
      return items.where((item) => item.entry.isFavorite).toList();
    }
    final status = _statusForTab(tab);
    return items.where((item) => item.entry.status == status).toList();
  }

  LibraryStatus _statusForTab(LibraryTab tab) => switch (tab) {
    LibraryTab.reading => LibraryStatus.reading,
    LibraryTab.planToRead => LibraryStatus.planToRead,
    LibraryTab.completed => LibraryStatus.completed,
    LibraryTab.onHold => LibraryStatus.onHold,
    LibraryTab.dropped => LibraryStatus.dropped,
    LibraryTab.favourites => LibraryStatus.reading,
  };

  ContinueEntry? _entryFor(List<ContinueEntry> entries, String mangaId) {
    for (final entry in entries) {
      if (entry.mangaId == mangaId) return entry;
    }
    return null;
  }

  Future<void> _openEntry(ContinueEntry entry) async {
    ref
        .read(readerNavigatorProvider)
        .openChapter(
          mangaId: entry.mangaId,
          chapterId: entry.chapterId,
          pageIndex: entry.resumePageIndex,
        );
  }

  Future<void> _openItem(LibraryItem item) async {
    final entry = _entryFor(
      ref.read(continueReadingProvider).value ?? const <ContinueEntry>[],
      item.manga.id,
    );
    if (entry != null) {
      await _openEntry(entry);
      return;
    }
    final chapter = await ref
        .read(libraryRepositoryProvider)
        .firstUnreadChapter(item.manga.id);
    if (chapter == null) {
      final total =
          ref.read(cardStatsProvider).value?[item.manga.id]?.totalChapters ?? 0;
      _snack(
        total == 0 ? MoriStrings.noChaptersYet : MoriStrings.nothingToResume,
      );
      return;
    }
    ref
        .read(readerNavigatorProvider)
        .openChapter(mangaId: item.manga.id, chapterId: chapter.id);
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _handleCardAction(
    BuildContext context,
    LibraryItem item,
    LibraryCardAction action, [
    LibraryStatus? status,
  ]) async {
    try {
      final repository = ref.read(libraryRepositoryProvider);
      switch (action) {
        case LibraryCardAction.continueReading:
          final entry = _entryFor(
            ref.read(continueReadingProvider).value ?? const <ContinueEntry>[],
            item.manga.id,
          );
          if (entry != null) {
            await _openEntry(entry);
          } else {
            final chapter = await repository.firstUnreadChapter(item.manga.id);
            if (chapter == null) {
              final total =
                  ref
                      .read(cardStatsProvider)
                      .value?[item.manga.id]
                      ?.totalChapters ??
                  0;
              _snack(
                total == 0
                    ? MoriStrings.noChaptersYet
                    : MoriStrings.nothingToResume,
              );
              return;
            }
            ref
                .read(readerNavigatorProvider)
                .openChapter(mangaId: item.manga.id, chapterId: chapter.id);
          }
        case LibraryCardAction.moveToShelf:
          final target =
              status ??
              await showMoveToShelfDialog(context, current: item.entry.status);
          if (target == null) return;
          await repository.updateStatus(item.manga.id, target);
        case LibraryCardAction.toggleFavourite:
          await repository.setFavorite(
            item.manga.id,
            isFavorite: !item.entry.isFavorite,
          );
        case LibraryCardAction.sources:
          await showDialog<void>(
            context: context,
            builder: (context) => Dialog(
              child: SourcesDialog(
                mangaId: item.manga.id,
                title: item.manga.title,
              ),
            ),
          );
        case LibraryCardAction.removeFromLibrary:
          final confirmed = await confirmDestructiveDialog(
            context,
            title: MoriStrings.removeConfirmTitle.replaceAll(
              '{title}',
              item.manga.title,
            ),
            body: MoriStrings.removeConfirmBody,
            confirmLabel: MoriStrings.confirm,
          );
          if (!confirmed) return;
          await repository.remove(item.manga.id);
          if (!mounted) return;
          _snack(
            MoriStrings.removedFromLibrary.replaceAll(
              '{title}',
              item.manga.title,
            ),
          );
      }
    } catch (error, stackTrace) {
      AppLogger.log.severe('Library action failed', error, stackTrace);
      if (!mounted) return;
      _snack(MoriStrings.actionFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final itemsAsync = ref.watch(libraryItemsProvider);
    final statsAsync = ref.watch(cardStatsProvider);
    final continueAsync = ref.watch(continueReadingProvider);
    final tab = ref.watch(libraryTabProvider);
    final counts = ref.watch(libraryTabCountsProvider);
    final query = ref.watch(librarySearchProvider);
    final searchAsync = ref.watch(librarySearchResultsProvider);
    final sort = ref.watch(librarySortProvider);

    final items = itemsAsync.value;
    final stats = statsAsync.value ?? const <String, LibraryCardStats>{};
    final entries = continueAsync.value ?? const <ContinueEntry>[];

    final searching = query.trim().isNotEmpty;
    final List<LibraryItem> visible;
    if (searching) {
      visible = searchAsync.value ?? const <LibraryItem>[];
    } else if (items == null) {
      visible = const <LibraryItem>[];
    } else {
      visible = _filter(items, tab);
    }

    final loading = itemsAsync.isLoading && items == null;
    final searchLoading =
        searching && searchAsync.isLoading && searchAsync.value == null;
    final failed = itemsAsync.hasError;

    final theme = Theme.of(context);
    final colors = theme.mori;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () {
          _searchFocus.requestFocus();
        },
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (query.isNotEmpty) _clearSearch();
        },
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 28, 32, 0),
            child: SizedBox(
              height: 44,
              child: Row(
                children: <Widget>[
                  Text(
                    MoriStrings.library,
                    style: theme.textTheme.displaySmall?.copyWith(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(width: 24),
                  SizedBox(
                    width: 220,
                    child: _SearchField(
                      controller: _searchController,
                      focusNode: _searchFocus,
                      query: query,
                      onChanged: _onSearchChanged,
                      onClear: _clearSearch,
                    ),
                  ),
                  const SizedBox(width: 12),
                  _SortButton(
                    sort: sort,
                    onSelected: (value) =>
                        ref.read(librarySortProvider.notifier).select(value),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: CustomScrollView(
              slivers: <Widget>[
                if (!searching && entries.isNotEmpty)
                  SliverToBoxAdapter(
                    child: _ContinueSection(
                      entries: entries,
                      stats: stats,
                      onOpen: _openEntry,
                    ),
                  ),
                if (!searching)
                  SliverToBoxAdapter(
                    child: _TabsRow(
                      counts: counts,
                      selected: tab,
                      focusNodes: _tabFocusNodes,
                      onSelected: (value) =>
                          ref.read(libraryTabProvider.notifier).select(value),
                    ),
                  ),
                if (searching)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12, top: 16),
                      child: Text(
                        MoriStrings.searchResultsHeading
                            .replaceAll(
                              '{n}',
                              '${searchAsync.value?.length ?? 0}',
                            )
                            .replaceAll('{query}', query),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                  )
                else
                  const SliverToBoxAdapter(child: SizedBox(height: 16)),
                if (loading || searchLoading)
                  const _LibrarySkeleton()
                else if (failed)
                  SliverToBoxAdapter(child: _ErrorState(onRetry: _retry))
                else if (visible.isEmpty)
                  SliverToBoxAdapter(
                    child: _EmptyState(
                      emptyLibrary: items != null && items.isEmpty,
                      query: searching ? query : null,
                      onBrowse: () =>
                          GoRouter.of(context).go(MoriDestination.browse.path),
                    ),
                  )
                else
                  SliverGrid.extent(
                    maxCrossAxisExtent: 140,
                    mainAxisSpacing: 18,
                    crossAxisSpacing: 18,
                    // 120:170 cover plus the title line needs a tall cell;
                    // the default 1:1 grid clips the cover.
                    childAspectRatio: 0.58,
                    children: <Widget>[
                      for (final item in visible)
                        LibraryCard(
                          item: item,
                          stats: stats[item.manga.id],
                          continueEntry: _entryFor(entries, item.manga.id),
                          onOpen: () => _openItem(item),
                          onMenuAction: _handleCardAction,
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.focusNode,
    required this.query,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String query;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;
    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: colors.surfaceSunken,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: <Widget>[
          Icon(Icons.search, size: 16, color: colors.onSurfaceMuted),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              onChanged: onChanged,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colors.onSurface),
              decoration: InputDecoration(
                border: InputBorder.none,
                isDense: true,
                hintText: MoriStrings.searchLibrary,
                hintStyle: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colors.onSurfaceSubtle),
              ),
            ),
          ),
          if (query.isNotEmpty)
            IconButton(
              icon: Icon(Icons.close, size: 16),
              tooltip: MoriStrings.searchClearTooltip,
              onPressed: onClear,
            ),
        ],
      ),
    );
  }
}

class _SortButton extends StatelessWidget {
  const _SortButton({required this.sort, required this.onSelected});

  final LibrarySort sort;
  final ValueChanged<LibrarySort> onSelected;

  static const List<LibrarySort> _options = <LibrarySort>[
    LibrarySort.title,
    LibrarySort.recentlyAdded,
    LibrarySort.recentlyRead,
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;
    return PopupMenuButton<LibrarySort>(
      tooltip: MoriStrings.sortLibraryTooltip,
      initialValue: sort,
      onSelected: onSelected,
      itemBuilder: (context) => <PopupMenuEntry<LibrarySort>>[
        for (final option in _options)
          PopupMenuItem<LibrarySort>(
            value: option,
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 16,
                  child: option == sort
                      ? Icon(Icons.check, size: 14)
                      : const SizedBox.shrink(),
                ),
                const SizedBox(width: 8),
                Text(_label(option)),
              ],
            ),
          ),
      ],
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: colors.surfaceRaised,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: colors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              '${MoriStrings.sortPrefix}${_label(sort)}',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colors.onSurface),
            ),
            const SizedBox(width: 6),
            Icon(Icons.expand_more, size: 16, color: colors.onSurfaceMuted),
          ],
        ),
      ),
    );
  }

  String _label(LibrarySort sort) => switch (sort) {
    LibrarySort.title => MoriStrings.sortTitle,
    LibrarySort.recentlyAdded => MoriStrings.sortRecentlyAdded,
    LibrarySort.recentlyRead => MoriStrings.sortRecentlyRead,
    LibrarySort.manual => MoriStrings.sortRecentlyRead,
  };
}

class _TabsRow extends StatelessWidget {
  const _TabsRow({
    required this.counts,
    required this.selected,
    required this.focusNodes,
    required this.onSelected,
  });

  final Map<LibraryTab, int> counts;
  final LibraryTab selected;
  final List<FocusNode> focusNodes;
  final ValueChanged<LibraryTab> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;
    final tabs = <Widget>[];
    for (var index = 0; index < LibraryTab.values.length; index++) {
      if (index > 0) tabs.add(const SizedBox(width: 24));
      final tab = LibraryTab.values[index];
      tabs.add(
        _TabButton(
          label: _label(tab),
          count: counts[tab] ?? 0,
          selected: tab == selected,
          focusNode: focusNodes[index],
          onTap: () => onSelected(tab),
        ),
      );
    }
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: colors.border)),
      ),
      child: SizedBox(
        height: 40,
        child: Focus(
          onKeyEvent: (node, event) {
            if (event is! KeyDownEvent) return KeyEventResult.ignored;
            if (event.logicalKey != LogicalKeyboardKey.arrowLeft &&
                event.logicalKey != LogicalKeyboardKey.arrowRight) {
              return KeyEventResult.ignored;
            }
            final index = LibraryTab.values.indexOf(selected);
            final next = event.logicalKey == LogicalKeyboardKey.arrowRight
                ? (index + 1) % LibraryTab.values.length
                : (index - 1 + LibraryTab.values.length) %
                      LibraryTab.values.length;
            focusNodes[next].requestFocus();
            return KeyEventResult.handled;
          },
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(mainAxisSize: MainAxisSize.min, children: tabs),
          ),
        ),
      ),
    );
  }

  String _label(LibraryTab tab) => switch (tab) {
    LibraryTab.reading => MoriStrings.readingTab,
    LibraryTab.planToRead => MoriStrings.planToReadTab,
    LibraryTab.completed => MoriStrings.completedTab,
    LibraryTab.onHold => MoriStrings.onHoldTab,
    LibraryTab.dropped => MoriStrings.droppedTab,
    LibraryTab.favourites => MoriStrings.favouritesTab,
  };
}

class _TabButton extends StatefulWidget {
  const _TabButton({
    required this.label,
    required this.count,
    required this.selected,
    required this.focusNode,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final FocusNode focusNode;
  final VoidCallback onTap;

  @override
  State<_TabButton> createState() => _TabButtonState();
}

class _TabButtonState extends State<_TabButton> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focusVisible = false;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;
    return Focus(
      focusNode: widget.focusNode,
      onFocusChange: (hasFocus) => setState(() => _focusVisible = hasFocus),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          child: MoriFocusRing(
            visible: _focusVisible,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
              child: Container(
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: widget.selected
                      ? colors.surfaceSelected
                      : (_pressed || _hovered ? colors.surfaceHover : null),
                  borderRadius: BorderRadius.circular(6),
                  border: widget.selected
                      ? Border(
                          bottom: BorderSide(color: colors.accent, width: 2),
                        )
                      : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      widget.label,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: widget.selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: widget.selected
                            ? colors.onSurface
                            : colors.onSurfaceMuted,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${widget.count}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: widget.selected
                            ? colors.accent
                            : colors.onSurfaceMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ContinueSection extends StatelessWidget {
  const _ContinueSection({
    required this.entries,
    required this.stats,
    required this.onOpen,
  });

  final List<ContinueEntry> entries;
  final Map<String, LibraryCardStats> stats;
  final ValueChanged<ContinueEntry> onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SizedBox(height: 18),
          Text(
            MoriStrings.continueReadingHeading.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.08 * 12,
              color: colors.onSurfaceMuted,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 106,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: entries.length,
              separatorBuilder: (context, index) => const SizedBox(width: 16),
              itemBuilder: (context, index) {
                final entry = entries[index];
                return ContinueReadingCard(
                  entry: entry,
                  stats: stats[entry.mangaId],
                  onTap: () => onOpen(entry),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.emptyLibrary,
    required this.query,
    required this.onBrowse,
  });

  final bool emptyLibrary;
  final String? query;
  final VoidCallback onBrowse;

  @override
  Widget build(BuildContext context) {
    if (emptyLibrary) {
      return MoriEmptyState(
        icon: Icons.library_books,
        title: MoriStrings.libraryEmptyTitle,
        message: MoriStrings.libraryEmptyBrowseMessage,
        action: MoriButton(
          label: MoriStrings.goToBrowse,
          onPressed: onBrowse,
          tone: MoriButtonTone.primary,
        ),
      );
    }
    if (query != null && query!.isNotEmpty) {
      return MoriEmptyState(
        icon: Icons.search_off,
        title: '${MoriStrings.noTitlesMatch} “$query”.',
        message: MoriStrings.searchEmptyHint,
      );
    }
    return MoriEmptyState(
      icon: Icons.library_books,
      title: MoriStrings.nothingOnThisShelf,
      message: MoriStrings.shelfEmptyMessage,
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            MoriStrings.actionFailed,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: colors.danger),
          ),
          const SizedBox(height: 12),
          MoriButton(label: MoriStrings.tryAgain, onPressed: onRetry),
        ],
      ),
    );
  }
}

class _LibrarySkeleton extends StatelessWidget {
  const _LibrarySkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Static blocks only: no animation runs, so the skeleton respects
            // reduced-motion preference without a conditional.
            SizedBox(
              width: 260,
              child: Container(
                height: 98,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colors.surfaceRaised,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: colors.border),
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 52,
                      height: 76,
                      decoration: BoxDecoration(
                        color: colors.surfaceSunken,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Container(
                            width: 140,
                            height: 12,
                            color: colors.surfaceSunken,
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: 100,
                            height: 10,
                            color: colors.surfaceSunken,
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: 200,
                            height: 4,
                            color: colors.surfaceSunken,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: 620,
              child: Wrap(
                spacing: 18,
                runSpacing: 18,
                children: <Widget>[
                  for (var i = 0; i < 6; i++)
                    Container(
                      width: 140,
                      height: 210,
                      decoration: BoxDecoration(
                        color: colors.surfaceSunken,
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
