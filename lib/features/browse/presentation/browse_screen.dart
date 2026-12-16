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
import '../../../data/local/local_library_service.dart';
import '../../../data/sources/local/local_scan_result.dart';
import '../../../domain/enums/library_status.dart';
import '../../../domain/exceptions/library_entry_exists_exception.dart';
import '../../../domain/read_models/duplicate_hint.dart';
import '../../../domain/value_objects/title_normalizer.dart';
import '../../../shared/icons/mori_icons.dart';
import '../../../shared/widgets/mori_button.dart';
import '../../../shared/widgets/mori_page.dart';
import '../../../shared/widgets/mori_search_field.dart';
import '../../../shared/widgets/mori_segmented_control.dart';
import '../../../shared/widgets/mori_sheet.dart';
import '../application/browse_providers.dart';
import 'widgets/add_series_sheet.dart';
import 'widgets/browse_series_card.dart';

/// Which source the Browse tab is showing.
///
/// MangaDex is listed but disabled: the tab exists so the source picker is the
/// same control the Remote sources will use later, and a disabled segment with
/// a tooltip explains itself instead of pretending the source is missing.
enum _BrowseSource { local, mangaDex }

/// The Browse screen for the Local Files source (layout A).
///
/// Flow: pick a folder once → MORI scans it read-only → the grid lists every
/// series on disk → adding one snapshots it into the library. A series that is
/// already linked is badged "In library" and offers "View in Library" instead
/// of a second add, so the grid can never create a duplicate by accident.
class BrowseScreen extends ConsumerStatefulWidget {
  const BrowseScreen({super.key});

  @override
  ConsumerState<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends ConsumerState<BrowseScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  _BrowseSource _source = _BrowseSource.local;

  /// Series with an add already in flight, so a double activation (double
  /// tap, Enter held down) imports each series exactly once.
  final Set<String> _addingKeys = <String>{};

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    ref.read(browseSearchProvider.notifier).setQuery(value);
  }

  void _clearSearch() {
    _searchController.clear();
    ref.read(browseSearchProvider.notifier).clear();
  }

  void _snack(String message, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message), action: action));
  }

  Future<void> _changeFolder() async {
    final change = await ref
        .read(browseControllerProvider.notifier)
        .changeFolder();
    if (!mounted || change != BrowseFolderChange.invalid) return;
    _snack(MoriStrings.browseInvalidFolder);
  }

  Future<void> _refresh() async {
    try {
      final outcome = await ref
          .read(browseControllerProvider.notifier)
          .refresh();
      if (!mounted || outcome == null) return;
      final scan = outcome.scan;
      final hasProblems = scan.problems.isNotEmpty || scan.ignoredFiles > 0;
      _snack(
        MoriStrings.browseScanResult
            .replaceAll('{n}', '${scan.series.length}')
            .replaceAll('{m}', '${outcome.refresh.insertedChapters}'),
        action: hasProblems
            ? SnackBarAction(
                label: MoriStrings.browseDetailsAction,
                onPressed: () {
                  if (mounted) _showScanProblems(scan);
                },
              )
            : null,
      );
    } catch (error, stackTrace) {
      AppLogger.log.warning('Browse refresh failed', error, stackTrace);
      if (!mounted) return;
      _snack(MoriStrings.browseRefreshFailed);
    }
  }

  /// Opens the add sheet, or jumps to the Library for a linked series.
  Future<void> _activateSeries(
    LocalSeriesScan series, {
    required bool inLibrary,
  }) async {
    if (inLibrary) {
      _snack(MoriStrings.browseAlreadyInLibrary);
      context.go(MoriDestination.library.path);
      return;
    }

    final service = ref.read(localLibraryServiceProvider);
    var duplicates = const <DuplicateHint>[];
    try {
      duplicates = await service.findPossibleDuplicates(series.key);
    } catch (error, stackTrace) {
      // The hint is advice, not a gate: a failed duplicate read must not stop
      // the user from adding a series that is plainly on disk.
      AppLogger.log.warning(
        'Duplicate check failed for ${series.key}',
        error,
        stackTrace,
      );
    }
    if (!mounted) return;

    // The import runs inside the sheet (via `onConfirm`), so a generic
    // failure can leave the sheet open for a retry instead of closing it
    // before the outcome is known.
    await showMoriSheet<LibraryStatus?>(
      context,
      (_) => AddSeriesSheet(
        series: series,
        duplicates: duplicates,
        coverLoader: ref.read(browseCoverLoaderProvider),
        onConfirm: (status) => _confirmAdd(service, series, status),
      ),
    );
  }

  /// Imports [series] on the chosen shelf. Returns whether the sheet may
  /// close: `true` on success and on already-in-library (the grid badges the
  /// series from `watchLinkedKeys` either way), `false` on any other failure
  /// so the sheet stays open and usable.
  ///
  /// Single-flight per series: the key is claimed synchronously before the
  /// first `await`, so a second tap on Add while the import is running sees
  /// the claim and does not import twice.
  Future<bool> _confirmAdd(
    LocalLibraryService service,
    LocalSeriesScan series,
    LibraryStatus status,
  ) async {
    if (_addingKeys.contains(series.key)) return false;
    _addingKeys.add(series.key);
    try {
      await service.addSeries(series.key, status: status);
      if (mounted) {
        _snack(
          MoriStrings.browseAdded
              .replaceAll('{title}', series.details.title)
              .replaceAll('{shelf}', MoriStrings.libraryStatusLabel(status)),
          action: SnackBarAction(
            label: MoriStrings.browseViewInLibrary,
            onPressed: () {
              if (mounted) context.go(MoriDestination.library.path);
            },
          ),
        );
      }
      return true;
    } on LibraryEntryExistsException {
      if (mounted) _snack(MoriStrings.browseAlreadyInLibrary);
      return true;
    } catch (error, stackTrace) {
      AppLogger.log.severe(
        'Adding ${series.key} to the library failed',
        error,
        stackTrace,
      );
      if (mounted) _snack(MoriStrings.browseAddFailed);
      return false;
    } finally {
      _addingKeys.remove(series.key);
    }
  }

  /// The per-problem detail sheet behind the refresh SnackBar's Details
  /// action: every recorded problem (path + reason) and the ignored count.
  Future<void> _showScanProblems(LocalScanResult scan) async {
    await showMoriSheet<void>(context, (_) => _ScanProblemsSheet(scan: scan));
  }

  List<LocalSeriesScan> _filter(List<LocalSeriesScan> series, String query) {
    final needle = normalizeTitle(query);
    if (needle.isEmpty) return series;
    return <LocalSeriesScan>[
      for (final entry in series)
        if (normalizeTitle(entry.details.title).contains(needle)) entry,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final folder = ref.watch(browseFolderPathProvider).value;
    final snapshotAsync = ref.watch(browseControllerProvider);
    final linked =
        ref.watch(browseLinkedKeysProvider).value ?? const <String>{};
    final query = ref.watch(browseSearchProvider);
    final snapshot = snapshotAsync.value;
    final now = ref.read(clockProvider).now();

    final loading = snapshotAsync.isLoading && snapshot == null;
    final failed = snapshotAsync.hasError && snapshot == null;
    final series = snapshot?.result.series ?? const <LocalSeriesScan>[];
    final visible = _filter(series, query);
    final hasFolder = folder != null && folder.trim().isNotEmpty;
    final coverLoader = ref.watch(browseCoverLoaderProvider);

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
            title: MoriStrings.browse,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SizedBox(
                  width: 220,
                  child: MoriSearchField(
                    controller: _searchController,
                    focusNode: _searchFocus,
                    hintText: MoriStrings.browseSearchHint,
                    onChanged: _onSearchChanged,
                    onClear: _clearSearch,
                  ),
                ),
                const SizedBox(width: MoriSpacing.xs),
                MoriButton(
                  label: MoriStrings.refresh,
                  isLoading: snapshot?.isRefreshing ?? false,
                  onPressed: hasFolder ? _refresh : null,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: MoriSpacing.pageSide,
            ),
            child: Row(
              children: <Widget>[
                MoriSegmentedControl<_BrowseSource>(
                  semanticLabel: MoriStrings.browse,
                  segments: <MoriSegment<_BrowseSource>>[
                    const MoriSegment<_BrowseSource>(
                      value: _BrowseSource.local,
                      label: MoriStrings.localFiles,
                    ),
                    const MoriSegment<_BrowseSource>(
                      value: _BrowseSource.mangaDex,
                      label: MoriStrings.mangaDex,
                      enabled: false,
                      tooltip: MoriStrings.comingSoon,
                    ),
                  ],
                  value: _source,
                  onChanged: (value) => setState(() => _source = value),
                ),
                const SizedBox(width: MoriSpacing.md),
                if (hasFolder)
                  Expanded(
                    child: Row(
                      children: <Widget>[
                        Icon(
                          MoriIcons.folderOpen,
                          size: 14,
                          color: colors.onSurfaceMuted,
                        ),
                        const SizedBox(width: MoriSpacing.xs),
                        Expanded(
                          child: Tooltip(
                            message: folder,
                            child: Text(
                              _folderChip(folder, snapshot, now),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onSurfaceMuted,
                                letterSpacing: 0,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  const Spacer(),
                const SizedBox(width: MoriSpacing.md),
                MoriButton(
                  label: MoriStrings.changeFolder,
                  tone: MoriButtonTone.ghost,
                  size: MoriButtonSize.small,
                  onPressed: _changeFolder,
                ),
              ],
            ),
          ),
          const SizedBox(height: MoriSpacing.lg),
          Expanded(
            child: CustomScrollView(
              slivers: <Widget>[
                if (loading)
                  const _BrowseSkeleton()
                else if (failed)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: MoriEmptyState(
                      icon: MoriIcons.folderOpen,
                      title: MoriStrings.browseFolderUnavailableTitle,
                      message: MoriStrings.browseFolderUnavailableMessage
                          .replaceAll('{folder}', folder ?? ''),
                      action: Wrap(
                        alignment: WrapAlignment.center,
                        spacing: MoriSpacing.xs,
                        runSpacing: MoriSpacing.xs,
                        children: <Widget>[
                          MoriButton(
                            label: MoriStrings.tryAgain,
                            tone: MoriButtonTone.primary,
                            onPressed: () =>
                                ref.invalidate(browseControllerProvider),
                          ),
                          MoriButton(
                            label: MoriStrings.changeFolder,
                            onPressed: _changeFolder,
                          ),
                        ],
                      ),
                    ),
                  )
                else if (!hasFolder)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: MoriEmptyState(
                      icon: MoriIcons.folderOpen,
                      title: MoriStrings.browseNoFolderTitle,
                      message: MoriStrings.browseNoFolderMessage,
                      action: MoriButton(
                        label: MoriStrings.chooseFolder,
                        tone: MoriButtonTone.primary,
                        onPressed: _changeFolder,
                      ),
                    ),
                  )
                else if (visible.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: query.trim().isNotEmpty
                        ? MoriEmptyState(
                            icon: MoriIcons.magnifyingGlass,
                            title: MoriStrings.browseNoMatch.replaceAll(
                              '{query}',
                              query.trim(),
                            ),
                            message: MoriStrings.searchEmptyHint,
                          )
                        : MoriEmptyState(
                            icon: MoriIcons.folderOpen,
                            title: MoriStrings.browseEmptyTitle,
                            message: _emptyMessage(snapshot),
                            action: MoriButton(
                              label: MoriStrings.changeFolder,
                              onPressed: _changeFolder,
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
                      // Same cell as the Library grid: a 120:170 cover
                      // plus the title and chapter lines needs a tall
                      // cell, or the cover is clipped.
                      childAspectRatio: 0.58,
                      children: <Widget>[
                        for (final entry in visible)
                          BrowseSeriesCard(
                            key: ValueKey<String>(entry.key),
                            series: entry,
                            inLibrary: linked.contains(entry.key),
                            coverLoader: coverLoader,
                            onActivate: () => _activateSeries(
                              entry,
                              inLibrary: linked.contains(entry.key),
                            ),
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

  /// `{folder} · {n} series · scanned {time}`, with the count and age from the
  /// snapshot the grid is showing.
  static String _folderChip(
    String folder,
    BrowseSnapshot? snapshot,
    DateTime now,
  ) {
    final count = snapshot?.result.series.length ?? 0;
    final time = snapshot == null
        ? MoriStrings.browseTimeJustNow
        : MoriStrings.browseTimeAgo(snapshot.scannedAt, now);
    return MoriStrings.browseFolderChip
        .replaceAll('{folder}', folder)
        .replaceAll('{n}', '$count')
        .replaceAll('{time}', time);
  }

  static String _emptyMessage(BrowseSnapshot? snapshot) {
    final ignored = snapshot?.result.ignoredFiles ?? 0;
    if (ignored == 0) return MoriStrings.browseEmptyMessage;
    return MoriStrings.browseEmptyMessageIgnored.replaceAll('{n}', '$ignored');
  }
}

/// The detail sheet behind the refresh SnackBar's Details action: every
/// recorded problem (path + reason) and the ignored-files count.
class _ScanProblemsSheet extends StatelessWidget {
  const _ScanProblemsSheet({required this.scan});

  final LocalScanResult scan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.mori;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          MoriStrings.browseProblemsTitle,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: MoriSpacing.md),
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                for (final problem in scan.problems) ...<Widget>[
                  Text(
                    problem.path,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurface,
                      letterSpacing: 0,
                    ),
                  ),
                  const SizedBox(height: MoriSpacing.xxs),
                  Text(
                    problem.reason,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceMuted,
                      letterSpacing: 0,
                    ),
                  ),
                  const SizedBox(height: MoriSpacing.sm),
                ],
                Text(
                  MoriStrings.browseProblemsIgnored.replaceAll(
                    '{n}',
                    '${scan.ignoredFiles}',
                  ),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceMuted,
                    letterSpacing: 0,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: MoriSpacing.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            MoriButton(
              label: MoriStrings.dismiss,
              tone: MoriButtonTone.primary,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ],
    );
  }
}

/// The loading state: a label plus static placeholder covers.
///
/// Static on purpose — no shimmer, so reduced motion is respected without a
/// conditional — and the same cell size as the real grid, so the layout does
/// not jump when the scan lands.
class _BrowseSkeleton extends StatelessWidget {
  const _BrowseSkeleton();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: MoriSpacing.pageSide),
      sliver: SliverMainAxisGroup(
        slivers: <Widget>[
          SliverToBoxAdapter(
            child: Semantics(
              liveRegion: true,
              label: MoriStrings.browseScanning,
              child: Text(
                MoriStrings.browseScanning,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colors.onSurfaceMuted, letterSpacing: 0),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: MoriSpacing.md)),
          SliverGrid.extent(
            maxCrossAxisExtent: 140,
            mainAxisSpacing: 18,
            crossAxisSpacing: 18,
            childAspectRatio: 0.58,
            children: <Widget>[
              for (var index = 0; index < 12; index++)
                DecoratedBox(
                  decoration: MoriShape.decoration(
                    color: colors.surfaceSunken,
                    radius: MoriRadii.cover,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
