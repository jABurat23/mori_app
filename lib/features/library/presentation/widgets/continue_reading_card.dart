import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/elevation.dart';
import '../../../../app/theme/mori_colors.dart';
import '../../../../app/theme/mori_shape.dart';
import '../../../../app/theme/motion.dart';
import '../../../../app/theme/radii.dart';
import '../../../../domain/read_models/continue_entry.dart';
import '../../../../domain/read_models/library_card_stats.dart';
import '../../../../shared/widgets/mori_focus_ring.dart';
import '../../../../shared/widgets/mori_surface.dart';
import 'library_cover.dart';

/// One Continue Reading card: 260x98 on a v2 [MoriSurface] (radius 14).
///
/// The meta line depends on whether the entry resumes a chapter or offers the
/// next one. `isNext` entries carry no position, so their bar is hidden.
class ContinueReadingCard extends StatefulWidget {
  const ContinueReadingCard({
    super.key,
    required this.entry,
    this.stats,
    required this.onTap,
  });

  final ContinueEntry entry;
  final LibraryCardStats? stats;
  final VoidCallback onTap;

  @override
  State<ContinueReadingCard> createState() => _ContinueReadingCardState();
}

class _ContinueReadingCardState extends State<ContinueReadingCard> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focusVisible = false;
  final FocusNode _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  /// Brings this card fully into view when keyboard focus lands on it
  /// (0.8.1), so Tab never leaves focus on a clipped card. No animation
  /// under reduced motion.
  void _scrollIntoView() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final reduced = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      Scrollable.ensureVisible(
        context,
        duration: reduced ? Duration.zero : MoriMotion.control,
        curve: MoriMotion.standard,
      );
    });
  }

  String get _chapterLabel {
    final display = widget.entry.chapterNumberDisplay;
    return RegExp(r'^\d').hasMatch(display) ? 'Ch. $display' : display;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;
    final entry = widget.entry;
    final stats = widget.stats;

    final String meta;
    if (entry.isNext) {
      final unread = stats?.unreadChapters ?? 0;
      meta = unread > 0
          ? 'Next: $_chapterLabel · $unread unread'
          : 'Next: $_chapterLabel';
    } else {
      final page = (entry.resumePageIndex ?? 0) + 1;
      meta = '$_chapterLabel · page $page';
    }

    return Focus(
      focusNode: _focusNode,
      onFocusChange: (hasFocus) {
        setState(() => _focusVisible = hasFocus);
        if (hasFocus) {
          _scrollIntoView();
        }
      },
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          child: MoriFocusRing(
            visible: _focusVisible,
            borderRadius: MoriRadii.cardAll,
            // 0.8.1: surface's visual left edge stays on the page gutter.
            shiftLeft: MoriFocusRing.padding,
            child: SizedBox(
              height: 98,
              width: 260,
              child: MoriSurface(
                elevation: _hovered
                    ? MoriElevationLevel.e2
                    : MoriElevationLevel.e1,
                color: _pressed
                    ? colors.surfaceSelected
                    : (_hovered ? colors.surfaceHover : colors.surfaceRaised),
                padding: const EdgeInsets.all(10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LibraryCover(
                      title: entry.mangaTitle,
                      coverPath: entry.coverPath,
                      width: 52,
                      height: 76,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            entry.mangaTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w500,
                                  color: colors.onSurface,
                                ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            meta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: colors.onSurfaceMuted),
                          ),
                          const SizedBox(height: 8),
                          if (entry.isNext)
                            const SizedBox(height: 4)
                          else
                            ClipPath(
                              clipper: ShapeBorderClipper(
                                shape: MoriShape.r(MoriRadii.xs),
                              ),
                              child: LinearProgressIndicator(
                                // A null value is *indeterminate* to Material and
                                // animates forever — which both lies about a
                                // chapter that was opened but never scrolled
                                // (ReadingProgress.none) and keeps the frame
                                // pump alive. No saved fraction means zero.
                                value: entry.progressFraction ?? 0,
                                minHeight: 4,
                                color: colors.accent,
                                backgroundColor: colors.surfaceSunken,
                              ),
                            ),
                        ],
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
