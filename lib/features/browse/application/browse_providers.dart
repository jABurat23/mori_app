import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers/data_providers.dart';
import '../../../data/local/file_selector_folder_picker.dart';
import '../../../data/local/series_cover_loader.dart';
import '../../../data/sources/local/local_layout.dart';
import '../../../data/sources/local/local_scan_result.dart';
import '../../../domain/read_models/refresh_result.dart';
import '../../../domain/repositories/settings_repository.dart';
import '../../../domain/sources/folder_picker.dart';

/// Everything one Browse scan produces, plus when it finished.
///
/// [isRefreshing] is carried in the value instead of replacing it with
/// `AsyncLoading`, so a Refresh keeps the current grid visible (and the button
/// can disable itself) while the scan runs.
class BrowseSnapshot {
  const BrowseSnapshot({
    required this.result,
    required this.scannedAt,
    this.isRefreshing = false,
  });

  final LocalScanResult result;
  final DateTime scannedAt;
  final bool isRefreshing;

  BrowseSnapshot copyWith({
    LocalScanResult? result,
    DateTime? scannedAt,
    bool? isRefreshing,
  }) {
    return BrowseSnapshot(
      result: result ?? this.result,
      scannedAt: scannedAt ?? this.scannedAt,
      isRefreshing: isRefreshing ?? this.isRefreshing,
    );
  }
}

/// What a Refresh did, for the result SnackBar.
class BrowseRefreshOutcome {
  const BrowseRefreshOutcome({required this.refresh, required this.scan});

  final RefreshResult refresh;
  final LocalScanResult scan;
}

/// Outcome of the "Change folder…" flow.
enum BrowseFolderChange { cancelled, invalid, saved }

/// The Local Files root from settings, re-emitted on every write.
///
/// `null` means no folder has been chosen yet, which is a different state from
/// "the folder is configured but unreadable".
final browseFolderPathProvider = StreamProvider<String?>((ref) {
  return ref.watch(settingsRepositoryProvider).watch(settingsKeyLocalRoot);
});

/// The Browse grid's search text. Filtering is client-side over the scan; no
/// database query is involved.
class BrowseSearchNotifier extends Notifier<String> {
  @override
  String build() => '';

  void setQuery(String query) => state = query;

  void clear() => state = '';
}

final browseSearchProvider = NotifierProvider<BrowseSearchNotifier, String>(
  BrowseSearchNotifier.new,
);

/// Series already linked to the Local Files source, keyed by folder name.
final browseLinkedKeysProvider = StreamProvider<Set<String>>((ref) {
  return ref
      .watch(libraryRepositoryProvider)
      .watchLinkedKeys(LocalLayout.sourceId);
});

/// Native folder chooser. Tests override it with a fake.
final browseFolderPickerProvider = Provider<FolderPicker>(
  (ref) => const FileSelectorFolderPicker(),
);

/// The Browse cover LRU. One instance per provider scope, so navigation away
/// and back keeps the thumbnails that were already read.
final browseCoverLoaderProvider = Provider<SeriesCoverLoader>((ref) {
  return SeriesCoverLoader(reader: readSeriesCoverOffThread);
});

/// Scans the configured root for the Browse list and owns Refresh.
///
/// [build] re-runs whenever the folder setting changes, so saving a new folder
/// repairs or refreshes the list without a second code path. Refresh is
/// single-flight: a call while one is running returns `null` immediately.
class BrowseController extends AsyncNotifier<BrowseSnapshot> {
  @override
  Future<BrowseSnapshot> build() async {
    final folder = await ref.watch(browseFolderPathProvider.future);
    if (folder == null || folder.trim().isEmpty) {
      return BrowseSnapshot(
        result: _emptyScan,
        scannedAt: ref.read(clockProvider).now(),
      );
    }
    final result = await ref.watch(localLibraryServiceProvider).scanForBrowse();
    return BrowseSnapshot(
      result: result,
      scannedAt: ref.read(clockProvider).now(),
    );
  }

  /// Re-scans for the list **and** updates every linked series, keeping the
  /// current grid on screen. Returns `null` when there is no folder or when a
  /// refresh is already in flight.
  Future<BrowseRefreshOutcome?> refresh() async {
    final current = state.value;
    if (current == null || current.isRefreshing) {
      return null;
    }
    final folder = ref.read(browseFolderPathProvider).value;
    if (folder == null || folder.trim().isEmpty) {
      return null;
    }

    state = AsyncData<BrowseSnapshot>(current.copyWith(isRefreshing: true));
    try {
      final service = ref.read(localLibraryServiceProvider);
      final refresh = await service.refresh();
      final scan = await service.scanForBrowse();
      state = AsyncData<BrowseSnapshot>(
        BrowseSnapshot(result: scan, scannedAt: ref.read(clockProvider).now()),
      );
      return BrowseRefreshOutcome(refresh: refresh, scan: scan);
    } catch (error, stackTrace) {
      state = AsyncData<BrowseSnapshot>(current.copyWith(isRefreshing: false));
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  /// Asks the native picker for a folder, validates it, and persists it.
  ///
  /// Cancelling or choosing an unreadable path changes nothing. Saving emits
  /// on [browseFolderPathProvider], which rebuilds [build] and re-scans.
  Future<BrowseFolderChange> changeFolder() async {
    final current = ref.read(browseFolderPathProvider).value;
    final picked = await ref
        .read(browseFolderPickerProvider)
        .pickDirectory(initialDirectory: current);
    if (picked == null) {
      return BrowseFolderChange.cancelled;
    }
    if (!await isReadableDirectory(picked)) {
      return BrowseFolderChange.invalid;
    }
    await ref
        .read(settingsRepositoryProvider)
        .set(settingsKeyLocalRoot, picked);
    return BrowseFolderChange.saved;
  }
}

final browseControllerProvider =
    AsyncNotifierProvider<BrowseController, BrowseSnapshot>(
      BrowseController.new,
    );

/// Whether [path] is an existing directory whose listing can be read.
///
/// This is the pre-save validation for a picked folder: a path that exists but
/// raises on listing (permissions, a disconnected drive) is rejected before it
/// is written to settings, so a bad choice never makes the app look configured
/// while every operation fails.
Future<bool> isReadableDirectory(String path) async {
  final directory = Directory(path);
  try {
    if (!await directory.exists()) {
      return false;
    }
    // Reading one entry is enough to prove the listing works; it does not
    // enumerate a large folder just to validate it.
    await directory.list().take(1).drain<void>();
    return true;
  } on FileSystemException {
    return false;
  }
}

const LocalScanResult _emptyScan = LocalScanResult(
  series: <LocalSeriesScan>[],
  problems: <LocalProblem>[],
  ignoredFiles: 0,
);
