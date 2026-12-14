import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/elevation.dart';
import '../../../../app/theme/mori_colors.dart';
import '../../../../app/theme/mori_shape.dart';
import '../../../../app/theme/radii.dart';
import '../../../../app/theme/spacing.dart';
import '../../../../core/l10n/mori_strings.dart';
import '../../../../data/local/series_cover_loader.dart';
import '../../../../data/sources/local/local_scan_result.dart';
import '../../../../domain/enums/library_status.dart';
import '../../../../domain/read_models/duplicate_hint.dart';
import '../../../../shared/icons/mori_icons.dart';
import '../../../../shared/widgets/mori_button.dart';
import '../../../../shared/widgets/mori_surface.dart';
import 'series_cover_image.dart';

/// The add-to-library confirmation sheet.
///
/// It returns the chosen [LibraryStatus] from `showMoriSheet` when the user
/// confirms (Plan to read by default), or `null` on Cancel/Esc. When
/// [onConfirm] is given, the caller performs the import *before* the sheet
/// closes and reports whether it may close: success and already-in-library
/// close it, a generic failure returns `false` so the sheet stays open and
/// usable for a retry (`docs/prompts/0.9.0-browse.md` §3). Without
/// [onConfirm] the sheet pops the chosen shelf immediately, which is what
/// the sheet-level tests exercise. [duplicates] are read-only advice computed
/// before the sheet opened: the warning explains that adding creates a
/// separate entry rather than promising a merge MORI cannot do yet, and it
/// moves initial focus to Cancel so a duplicate cannot be confirmed by an
/// absent-minded Enter.
class AddSeriesSheet extends StatefulWidget {
  const AddSeriesSheet({
    super.key,
    required this.series,
    required this.duplicates,
    required this.coverLoader,
    this.onConfirm,
  });

  final LocalSeriesScan series;
  final List<DuplicateHint> duplicates;
  final SeriesCoverLoader coverLoader;

  /// Runs the import for the chosen shelf; `true` closes the sheet.
  final Future<bool> Function(LibraryStatus status)? onConfirm;

  @override
  State<AddSeriesSheet> createState() => _AddSeriesSheetState();
}

class _AddSeriesSheetState extends State<AddSeriesSheet> {
  LibraryStatus _status = LibraryStatus.planToRead;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.mori;
    final series = widget.series;
    final duplicates = widget.duplicates;
    final chapters = series.chapters.length;
    final subtitle = MoriStrings.browseSeriesSubtitle.replaceAll(
      '{n}',
      '$chapters',
    );
    final hasWarning = duplicates.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _SheetCover(series: series, loader: widget.coverLoader),
            const SizedBox(width: MoriSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    series.details.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: MoriSpacing.xxs),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceMuted,
                      letterSpacing: 0,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: MoriSpacing.md),
        _shelfMenu(colors),
        if (hasWarning) ...<Widget>[
          const SizedBox(height: MoriSpacing.md),
          MoriSurface(
            padding: const EdgeInsets.all(MoriSpacing.sm),
            color: colors.surfaceSunken,
            elevation: MoriElevationLevel.e0,
            child: Text(
              _duplicateWarning(duplicates),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurface,
                letterSpacing: 0,
              ),
            ),
          ),
        ],
        const SizedBox(height: MoriSpacing.lg),
        // A Wrap, not a Row: at 150% text the two labels together can exceed
        // the sheet width, and wrapping to a second right-aligned line beats
        // overflowing (found by the both-themes sweep test).
        Wrap(
          alignment: WrapAlignment.end,
          spacing: MoriSpacing.xs,
          runSpacing: MoriSpacing.xs,
          children: <Widget>[
            MoriButton(
              label: MoriStrings.cancel,
              tone: MoriButtonTone.ghost,
              autofocus: hasWarning,
              onPressed: () => Navigator.of(context).pop(),
            ),
            MoriButton(
              label: MoriStrings.browseAddToLibrary,
              tone: MoriButtonTone.primary,
              autofocus: !hasWarning,
              onPressed: _confirm,
            ),
          ],
        ),
      ],
    );
  }

  /// Runs the caller's import, then closes only when it says the sheet may
  /// close. A `false` result (generic failure, or a duplicate tap while an
  /// import is already running) leaves the sheet exactly as it was.
  Future<void> _confirm() async {
    final confirm = widget.onConfirm;
    if (confirm == null) {
      Navigator.of(context).pop(_status);
      return;
    }
    final shouldClose = await confirm(_status);
    if (!mounted || !shouldClose) return;
    Navigator.of(context).pop(_status);
  }

  /// The shelf picker: a menu button naming the shelf the series will land on.
  Widget _shelfMenu(MoriColors colors) {
    return MenuAnchor(
      style: MenuStyle(
        shape: WidgetStatePropertyAll(
          MoriShape.menu(side: BorderSide(color: colors.border)),
        ),
        backgroundColor: WidgetStatePropertyAll(colors.surfaceRaised),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(MoriSpacing.xxs)),
      ),
      builder: (context, controller, child) => MoriButton(
        label: MoriStrings.browseShelfLabel.replaceAll(
          '{shelf}',
          MoriStrings.libraryStatusLabel(_status),
        ),
        icon: MoriIcons.caretDown,
        size: MoriButtonSize.small,
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
      ),
      menuChildren: <Widget>[
        for (final status in LibraryStatus.values)
          MenuItemButton(
            onPressed: () => setState(() => _status = status),
            child: Text(MoriStrings.libraryStatusLabel(status)),
          ),
      ],
    );
  }

  /// One sentence naming the first matching title and every source involved.
  ///
  /// The union is deduplicated and order-preserving so a title linked to both
  /// Locals and MangaDex reads "Local files, MangaDex" once, never twice.
  static String _duplicateWarning(List<DuplicateHint> duplicates) {
    final sources = <String>{};
    for (final hint in duplicates) {
      if (hint.sourceNames.isEmpty) {
        sources.add(MoriStrings.localFiles);
      } else {
        sources.addAll(hint.sourceNames);
      }
    }
    return MoriStrings.browseDuplicateWarning
        .replaceAll('{title}', duplicates.first.title)
        .replaceAll('{sources}', sources.join(', '));
  }
}

class _SheetCover extends StatelessWidget {
  const _SheetCover({required this.series, required this.loader});

  final LocalSeriesScan series;
  final SeriesCoverLoader loader;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: MoriRadii.coverAll,
      child: SizedBox(
        width: 72,
        height: 100,
        child: SeriesCoverImage(
          series: series,
          loader: loader,
          initialFontSize: 26,
        ),
      ),
    );
  }
}
