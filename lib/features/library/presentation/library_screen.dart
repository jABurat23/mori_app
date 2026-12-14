import 'package:flutter/gestures.dart'
    show GestureBinding, PointerScrollEvent, PointerSignalEvent;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers/data_providers.dart';
import '../../../app/shell/mori_destination.dart';
import '../../../app/theme/mori_colors.dart';
import '../../../app/theme/mori_shape.dart';
import '../../../app/theme/radii.dart';
import '../../../app/theme/spacing.dart';
import '../../../core/l10n/mori_strings.dart';
import '../../../core/logging/app_logger.dart';
import '../../../domain/enums/library_sort.dart';
import '../../../domain/enums/library_status.dart';
import '../../../domain/read_models/continue_entry.dart';
import '../../../domain/read_models/library_card_stats.dart';
import '../../../domain/read_models/library_item.dart';
import '../../../shared/icons/mori_icons.dart';
import '../../../shared/widgets/mori_button.dart';
import '../../../shared/widgets/mori_page.dart';
import '../../../shared/widgets/mori_search_field.dart';
import '../../../shared/widgets/mori_segmented_control.dart';
import '../../../shared/widgets/mori_sheet.dart';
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

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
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
          await showMoriSheet<void>(
            context,
            (context) =>
                SourcesDialog(mangaId: item.manga.id, title: item.manga.title),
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
          MoriPageHeader(
            title: MoriStrings.library,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SizedBox(
                  width: 220,
                  child: MoriSearchField(
                    controller: _searchController,
                    focusNode: _searchFocus,
                    onChanged: _onSearchChanged,
                    onClear: _clearSearch,
                  ),
                ),
                const SizedBox(width: MoriSpacing.sm),
                _SortButton(
                  sort: sort,
                  onSelected: (value) =>
                      ref.read(librarySortProvider.notifier).select(value),
                ),
              ],
            ),
          ),
          Expanded(
            child: CustomScrollView(
              slivers: <Widget>[
                if (!searching && entries.isNotEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: MoriSpacing.pageSide,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: _ContinueSection(
                        entries: entries,
                        stats: stats,
                        onOpen: _openEntry,
                      ),
                    ),
                  ),
                if (!searching)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: MoriSpacing.pageSide,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: _ShelvesBar(
                        counts: counts,
                        selected: tab,
                        onSelected: (value) =>
                            ref.read(libraryTabProvider.notifier).select(value),
                      ),
                    ),
                  ),
                if (searching)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: MoriSpacing.pageSide,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(
                          bottom: MoriSpacing.sm,
                          top: MoriSpacing.md,
                        ),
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
                    ),
                  )
                else
                  const SliverToBoxAdapter(child: SizedBox(height: 16)),
                if (loading || searchLoading)
                  const _LibrarySkeleton()
                else if (failed)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: MoriSpacing.pageSide,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: _ErrorState(onRetry: _retry),
                    ),
                  )
                else if (visible.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: MoriSpacing.pageSide,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: _EmptyState(
                        emptyLibrary: items != null && items.isEmpty,
                        query: searching ? query : null,
                        onBrowse: () =>
                            GoRouter.of(context)
                                .go(MoriDestination.browse.path),
                      ),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: MoriSpacing.pageSide,
                    ),
                    sliver: SliverGrid.extent(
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
                  ),
              ],
            ),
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
      shape: MoriShape.menu(side: BorderSide(color: colors.border)),
      color: colors.surfaceRaised,
      elevation: 8,
      itemBuilder: (context) => <PopupMenuEntry<LibrarySort>>[
        for (final option in _options)
          PopupMenuItem<LibrarySort>(
            value: option,
            height: 34,
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 16,
                  child: option == sort
                      ? Icon(MoriIcons.check, size: 14, color: colors.accent)
                      : const SizedBox.shrink(),
                ),
                const SizedBox(width: MoriSpacing.xs),
                Text(
                  _label(option),
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colors.onSurface),
                ),
              ],
            ),
          ),
      ],
      child: DecoratedBox(
        decoration: MoriShape.decoration(
          color: colors.surfaceRaised,
          radius: MoriRadii.control,
          side: BorderSide(color: colors.border),
        ),
        child: SizedBox(
          height: 32,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: MoriSpacing.sm),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '${MoriStrings.sortPrefix}${_label(sort)}',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colors.onSurface),
                ),
                const SizedBox(width: MoriSpacing.xs),
                Icon(
                  MoriIcons.caretDown,
                  size: 16,
                  color: colors.onSurfaceMuted,
                ),
              ],
            ),
          ),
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

/// The shelf picker: the six shelves as a v2 segmented control with counts.
///
/// Horizontal scrolling keeps the control usable at 150% text scale in the
/// minimum window instead of overflowing the page gutter.
class _ShelvesBar extends StatelessWidget {
  const _ShelvesBar({
    required this.counts,
    required this.selected,
    required this.onSelected,
  });

  final Map<LibraryTab, int> counts;
  final LibraryTab selected;
  final ValueChanged<LibraryTab> onSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: MoriSegmentedControl<LibraryTab>(
        semanticLabel: MoriStrings.library,
        segments: <MoriSegment<LibraryTab>>[
          for (final tab in LibraryTab.values)
            MoriSegment<LibraryTab>(
              value: tab,
              label: _label(tab),
              count: counts[tab] ?? 0,
            ),
        ],
        value: selected,
        onChanged: onSelected,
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

class _ContinueSection extends StatefulWidget {
  const _ContinueSection({
    required this.entries,
    required this.stats,
    required this.onOpen,
  });

  final List<ContinueEntry> entries;
  final Map<String, LibraryCardStats> stats;
  final ValueChanged<ContinueEntry> onOpen;

  @override
  State<_ContinueSection> createState() => _ContinueSectionState();
}

class _ContinueSectionState extends State<_ContinueSection> {
  final ScrollController _controller = ScrollController();
  bool _fadeVisible = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_syncFade);
    // The controller has no clients until the first layout, so the initial
    // overflow state can only be read after the first frame.
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncFade());
  }

  @override
  void didUpdateWidget(covariant _ContinueSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncFade());
  }

  /// A vertical wheel tick over the row scrolls the row sideways (0.8.1).
  ///
  /// Trackpad horizontal deltas are left to the [Scrollable], which handles
  /// them on axis; only the vertical component is converted here, because a
  /// horizontal [Scrollable] ignores it.
  ///
  /// The event is claimed through the pointer-signal resolver. Without that,
  /// the page's own vertical scrollable would also register for the same
  /// tick and scroll the page down while the row slid sideways. Registration
  /// happens only when the row can actually move; at either end the page
  /// keeps the tick, which is what a user expects at the end of a row.
  void _handlePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !_controller.hasClients) {
      return;
    }
    if (event.scrollDelta.dx != 0) {
      return;
    }
    if (_rowTarget(event.scrollDelta.dy) == _controller.position.pixels) {
      return;
    }
    GestureBinding.instance.pointerSignalResolver.register(event, (resolved) {
      final scroll = resolved as PointerScrollEvent;
      if (!mounted || !_controller.hasClients) return;
      _controller.position.jumpTo(_rowTarget(scroll.scrollDelta.dy));
      // Claim the tick so the page below does not scroll as well.
      scroll.respond(allowPlatformDefault: false);
    });
  }

  /// The row's clamped scroll offset after a wheel delta of [dy].
  double _rowTarget(double dy) {
    final position = _controller.position;
    return (position.pixels + dy).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
  }

  @override
  void dispose() {
    _controller.removeListener(_syncFade);
    _controller.dispose();
    super.dispose();
  }

  /// The right-edge fade exists only while the row actually overflows and
  /// the end is not already in view (0.8.1 scroll hint).
  void _syncFade() {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    final visible =
        position.maxScrollExtent > 0.5 &&
        position.pixels < position.maxScrollExtent - 0.5;
    if (visible != _fadeVisible && mounted) {
      setState(() => _fadeVisible = visible);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;
    return Padding(
      padding: const EdgeInsets.only(bottom: MoriSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SizedBox(height: MoriSpacing.lg),
          MoriSectionLabel(MoriStrings.continueReadingHeading),
          const SizedBox(height: MoriSpacing.sm),
          SizedBox(
            height: 106,
            child: Stack(
              children: <Widget>[
                Listener(
                  onPointerSignal: _handlePointerSignal,
                  child: ListView.separated(
                    controller: _controller,
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.entries.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(width: 16),
                    itemBuilder: (context, index) {
                      final entry = widget.entries[index];
                      return ContinueReadingCard(
                        entry: entry,
                        stats: widget.stats[entry.mangaId],
                        onTap: () => widget.onOpen(entry),
                      );
                    },
                  ),
                ),
                if (_fadeVisible)
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    width: 32,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        key: const ValueKey<String>('continue-row-fade'),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: <Color>[
                              colors.surface.withValues(alpha: 0),
                              colors.surface,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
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
        icon: MoriIcons.library,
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
        icon: MoriIcons.magnifyingGlass,
        title: '${MoriStrings.noTitlesMatch} “$query”.',
        message: MoriStrings.searchEmptyHint,
      );
    }
    return MoriEmptyState(
      icon: MoriIcons.library,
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
        padding: const EdgeInsets.symmetric(
          horizontal: MoriSpacing.pageSide,
          vertical: MoriSpacing.md,
        ),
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
                decoration: MoriShape.decoration(
                  color: colors.surfaceRaised,
                  radius: MoriRadii.card,
                  side: BorderSide(color: colors.border),
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 52,
                      height: 76,
                      decoration: MoriShape.decoration(
                        color: colors.surfaceSunken,
                        radius: MoriRadii.cover,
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
                      decoration: MoriShape.decoration(
                        color: colors.surfaceSunken,
                        radius: MoriRadii.cover,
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
