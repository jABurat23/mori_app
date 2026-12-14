import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers/data_providers.dart';
import '../../../app/theme/mori_colors.dart';
import '../../../app/theme/spacing.dart';
import '../../../core/l10n/mori_strings.dart';
import '../../../core/logging/app_logger.dart';
import '../../../domain/entities/manga_source.dart';
import '../../../domain/entities/source.dart';
import '../../../domain/enums/library_status.dart';
import '../../../shared/widgets/mori_button.dart';
import '../../../shared/widgets/mori_sheet.dart';

/// Shows a destructive confirmation with focus starting on Cancel.
///
/// Returns `false` when the user cancels, presses Esc, or the sheet is dismissed
/// in any other way; the caller performs no write unless it is `true`.
///
/// Migrated to a sheet in v0.8.0 (Visual language v2) with its text, button
/// order and Cancel-first default focus unchanged.
Future<bool> confirmDestructiveDialog(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
}) async {
  final result = await showMoriSheet<bool>(
    context,
    (_) =>
        _ConfirmSheetBody(title: title, body: body, confirmLabel: confirmLabel),
  );
  return result ?? false;
}

class _ConfirmSheetBody extends StatelessWidget {
  const _ConfirmSheetBody({
    required this.title,
    required this.body,
    required this.confirmLabel,
  });

  final String title;
  final String body;
  final String confirmLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.mori;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(title, style: theme.textTheme.titleMedium),
        const SizedBox(height: MoriSpacing.sm),
        Text(
          body,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.onSurfaceMuted,
          ),
        ),
        const SizedBox(height: MoriSpacing.xl),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            MoriButton(
              key: const ValueKey<String>('confirm-cancel'),
              label: MoriStrings.cancel,
              autofocus: true,
              onPressed: () => Navigator.of(context).pop(false),
            ),
            const SizedBox(width: MoriSpacing.xs),
            MoriButton(
              key: const ValueKey<String>('confirm-confirm'),
              label: confirmLabel,
              tone: MoriButtonTone.destructive,
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      ],
    );
  }
}

/// Asks which shelf to move a title to.
///
/// The current shelf is not offered, so the dialog cannot be a no-op.
Future<LibraryStatus?> showMoveToShelfDialog(
  BuildContext context, {
  required LibraryStatus current,
}) {
  return showDialog<LibraryStatus>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(MoriStrings.moveToShelfTitle),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (final status in LibraryStatus.values)
              if (status != current)
                ListTile(
                  title: Text(MoriStrings.libraryStatusLabel(status)),
                  onTap: () => Navigator.of(dialogContext).pop(status),
                ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(MoriStrings.cancel),
        ),
      ],
    ),
  );
}

/// Lists every source link of a title with a per-link Unlink action.
///
/// Unlinking erases that source's chapters, progress and bookmarks; the sheet
/// asks for confirmation first and reports the result in a SnackBar.
class SourcesDialog extends ConsumerStatefulWidget {
  const SourcesDialog({super.key, required this.mangaId, required this.title});

  final String mangaId;
  final String title;

  @override
  ConsumerState<SourcesDialog> createState() => _SourcesDialogState();
}

class _SourcesDialogState extends ConsumerState<SourcesDialog> {
  List<Source> _sources = const <Source>[];
  bool _sourcesLoading = true;
  String? _sourcesError;

  @override
  void initState() {
    super.initState();
    _loadSources();
  }

  Future<void> _loadSources() async {
    try {
      final sources = await ref
          .read(sourceRepositoryProvider)
          .watchInstalled()
          .first;
      if (!mounted) return;
      setState(() {
        _sources = sources;
        _sourcesLoading = false;
      });
    } catch (error, stackTrace) {
      AppLogger.log.severe(
        'Failed to load installed sources',
        error,
        stackTrace,
      );
      if (!mounted) return;
      setState(() {
        _sourcesError = '$error';
        _sourcesLoading = false;
      });
    }
  }

  Future<void> _unlink(
    MangaSource link,
    Source source,
    int chapterCount,
  ) async {
    final confirmed = await confirmDestructiveDialog(
      context,
      title: MoriStrings.unlink
          .replaceAll('{source}', source.displayName)
          .replaceAll('{title}', widget.title),
      body: MoriStrings.unlinkConfirmBody.replaceAll('{n}', '$chapterCount'),
      confirmLabel: MoriStrings.unlinkAction,
    );
    if (!confirmed) return;

    try {
      await ref.read(libraryRepositoryProvider).unlinkSource(link.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            MoriStrings.unlinkedSource.replaceAll(
              '{source}',
              source.displayName,
            ),
          ),
        ),
      );
    } catch (error, stackTrace) {
      AppLogger.log.severe('Failed to unlink source', error, stackTrace);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text(MoriStrings.actionFailed)));
    }
  }

  Source? _sourceFor(List<Source> sources, String sourceId) {
    for (final source in sources) {
      if (source.id == sourceId) return source;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.mori;
    final links = ref
        .read(libraryRepositoryProvider)
        .watchLinks(widget.mangaId);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(MoriStrings.sourcesTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: MoriSpacing.md),
        if (_sourcesLoading)
          const Center(
            child: SizedBox(
              height: 24,
              width: 24,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          )
        else if (_sourcesError != null)
          Text(
            MoriStrings.actionFailed,
            style: theme.textTheme.bodyMedium?.copyWith(color: colors.danger),
          )
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 360),
            child: StreamBuilder<List<MangaSource>>(
              stream: links,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Text(
                    MoriStrings.actionFailed,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.danger,
                    ),
                  );
                }
                final linkList = snapshot.data ?? const <MangaSource>[];
                if (linkList.isEmpty) {
                  return Text(
                    MoriStrings.nothingOnThisShelf,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceMuted,
                    ),
                  );
                }
                return ListView.builder(
                  shrinkWrap: true,
                  itemCount: linkList.length,
                  itemBuilder: (context, index) {
                    final link = linkList[index];
                    final source = _sourceFor(_sources, link.sourceId);
                    final name =
                        source?.displayName ??
                        link.sourceTitle ??
                        link.sourceId;
                    // A row rather than a ListTile: the v2 button (with its
                    // focus-ring reserve) is wider than a ListTile trailing
                    // slot allows at sheet widths.
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: MoriSpacing.xs,
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  name,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colors.onSurface,
                                  ),
                                ),
                                Text(
                                  '${link.chapterCount ?? 0} chapters · '
                                  '${MoriStrings.sourceStatusLabel(link.status)}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: MoriSpacing.sm),
                          MoriButton(
                            label: MoriStrings.unlinkAction,
                            tone: MoriButtonTone.danger,
                            size: MoriButtonSize.small,
                            onPressed: source == null
                                ? null
                                : () => _unlink(
                                    link,
                                    source,
                                    link.chapterCount ?? 0,
                                  ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        const SizedBox(height: MoriSpacing.xl),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            MoriButton(
              label: MoriStrings.cancel,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ],
    );
  }
}
