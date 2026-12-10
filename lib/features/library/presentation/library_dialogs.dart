import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers/data_providers.dart';
import '../../../core/l10n/mori_strings.dart';
import '../../../core/logging/app_logger.dart';
import '../../../domain/entities/manga_source.dart';
import '../../../domain/entities/source.dart';
import '../../../domain/enums/library_status.dart';
import '../../../shared/widgets/mori_button.dart';

/// Shows a destructive confirmation with focus starting on Cancel.
///
/// Returns `false` when the user cancels, presses Esc, or the dialog is dismissed
/// in any other way; the caller performs no write unless it is `true`.
Future<bool> confirmDestructiveDialog(
  BuildContext context, {
  required String title,
  required String body,
  required String confirmLabel,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: <Widget>[
        TextButton(
          key: const ValueKey<String>('confirm-cancel'),
          autofocus: true,
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(MoriStrings.cancel),
        ),
        const SizedBox(width: 8),
        MoriButton(
          key: const ValueKey<String>('confirm-confirm'),
          label: confirmLabel,
          onPressed: () => Navigator.of(dialogContext).pop(true),
          tone: MoriButtonTone.danger,
        ),
      ],
    ),
  );
  return result ?? false;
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
/// Unlinking erases that source's chapters, progress and bookmarks; the dialog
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
    final links = ref
        .read(libraryRepositoryProvider)
        .watchLinks(widget.mangaId);

    return AlertDialog(
      title: Text(MoriStrings.sourcesTitle),
      content: SizedBox(
        width: 440,
        child: _sourcesLoading
            ? const Center(
                child: SizedBox(
                  height: 24,
                  width: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            : _sourcesError != null
            ? Text(MoriStrings.actionFailed)
            : StreamBuilder<List<MangaSource>>(
                stream: links,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Text(MoriStrings.actionFailed);
                  }
                  final linkList = snapshot.data ?? const <MangaSource>[];
                  if (linkList.isEmpty) {
                    return Text(MoriStrings.nothingOnThisShelf);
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
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(name),
                        subtitle: Text(
                          '${link.chapterCount ?? 0} chapters · '
                          '${MoriStrings.sourceStatusLabel(link.status)}',
                        ),
                        trailing: TextButton(
                          onPressed: source == null
                              ? null
                              : () => _unlink(
                                  link,
                                  source,
                                  link.chapterCount ?? 0,
                                ),
                          child: Text(MoriStrings.unlinkAction),
                        ),
                      );
                    },
                  );
                },
              ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(MoriStrings.cancel),
        ),
      ],
    );
  }
}
