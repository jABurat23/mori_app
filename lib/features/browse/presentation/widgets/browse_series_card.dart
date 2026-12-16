import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/mori_colors.dart';
import '../../../../app/theme/mori_shape.dart';
import '../../../../app/theme/motion.dart';
import '../../../../app/theme/radii.dart';
import '../../../../app/theme/spacing.dart';
import '../../../../core/l10n/mori_strings.dart';
import '../../../../data/local/series_cover_loader.dart';
import '../../../../data/sources/local/local_scan_result.dart';
import '../../../../shared/widgets/mori_button.dart';
import '../../../../shared/widgets/mori_focus_ring.dart';
import 'series_cover_image.dart';

/// One series in the Browse grid.
///
/// The whole card is one focus stop: Enter or Space activates it, Tab reaches
/// it in visual order, and hover or keyboard focus reveals the bottom action
/// overlay. A series that is already linked shows the "In library" pill and
/// the overlay says "View in Library" instead of offering a second add.
class BrowseSeriesCard extends StatefulWidget {
  const BrowseSeriesCard({
    super.key,
    required this.series,
    required this.inLibrary,
    required this.coverLoader,
    required this.onActivate,
  });

  final LocalSeriesScan series;
  final bool inLibrary;
  final SeriesCoverLoader coverLoader;
  final VoidCallback onActivate;

  @override
  State<BrowseSeriesCard> createState() => _BrowseSeriesCardState();
}

class _BrowseSeriesCardState extends State<BrowseSeriesCard> {
  bool _hovered = false;
  bool _focusVisible = false;
  final FocusNode _focusNode = FocusNode(debugLabel: 'browse-series');

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.space) {
      widget.onActivate();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.mori;
    final series = widget.series;
    final chapters = series.chapters.length;
    final chapterLabel = MoriStrings.chapters.replaceAll('{n}', '$chapters');
    final showOverlay = _hovered || _focusVisible;

    return Semantics(
      button: true,
      label: widget.inLibrary
          ? '${series.details.title}, $chapterLabel, ${MoriStrings.browseInLibrary}'
          : '${series.details.title}, $chapterLabel',
      child: Focus(
        focusNode: _focusNode,
        onFocusChange: (hasFocus) => setState(() => _focusVisible = hasFocus),
        onKeyEvent: _onKey,
        child: MouseRegion(
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              _focusNode.requestFocus();
              widget.onActivate();
            },
            child: MoriFocusRing(
              visible: _focusVisible,
              borderRadius: MoriRadii.coverAll,
              // Same gutter compensation as the Library card: the ring may
              // extend into the page gutter, the cover may not.
              shiftLeft: MoriFocusRing.padding + 3,
              child: AnimatedContainer(
                duration: MoriMotion.hover,
                curve: Curves.easeOut,
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
                decoration: MoriShape.decoration(
                  color: _hovered ? colors.surfaceHover : Colors.transparent,
                  radius: MoriRadii.cover,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          Material(
                            shape: MoriShape.cover(
                              side: BorderSide(color: colors.border),
                            ),
                            color: colors.surfaceSunken,
                            clipBehavior: Clip.antiAlias,
                            child: SeriesCoverImage(
                              series: series,
                              loader: widget.coverLoader,
                            ),
                          ),
                          if (widget.inLibrary)
                            const Positioned(
                              left: 8,
                              top: 8,
                              child: _InLibraryPill(),
                            ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: _ActionOverlay(
                              visible: showOverlay,
                              inLibrary: widget.inLibrary,
                              onPressed: widget.onActivate,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Tooltip(
                      message: series.details.title,
                      child: Text(
                        series.details.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w500,
                          color: colors.onSurface,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      chapterLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceMuted,
                        letterSpacing: 0,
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

class _ActionOverlay extends StatelessWidget {
  const _ActionOverlay({
    required this.visible,
    required this.inLibrary,
    required this.onPressed,
  });

  final bool visible;
  final bool inLibrary;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: MoriMotion.hover,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                colors.surface.withValues(alpha: 0),
                colors.surface.withValues(alpha: 0.92),
              ],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(MoriSpacing.xs),
            // Pointer affordance only: the card itself is the keyboard stop,
            // so the overlay must not add a second Tab target per card.
            child: ExcludeFocus(
              child: MoriButton(
                label: inLibrary
                    ? MoriStrings.browseViewInLibrary
                    : MoriStrings.browseAddToLibrary,
                size: MoriButtonSize.small,
                tone: inLibrary
                    ? MoriButtonTone.secondary
                    : MoriButtonTone.primary,
                onPressed: onPressed,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InLibraryPill extends StatelessWidget {
  const _InLibraryPill();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;
    return DecoratedBox(
      decoration: MoriShape.decoration(
        color: colors.accent,
        radius: MoriRadii.pill,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: MoriSpacing.xs,
          vertical: MoriSpacing.xxs,
        ),
        child: Text(
          MoriStrings.browseInLibrary,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: colors.onAccent, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }
}
