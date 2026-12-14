import 'package:material_ui/material_ui.dart';

import '../../app/theme/mori_colors.dart';
import '../../app/theme/mori_shape.dart';
import '../../app/theme/radii.dart';
import '../../app/theme/spacing.dart';
import '../../app/theme/typography.dart';

/// The one page header for every screen (Visual language v2).
///
/// Title left edge = page content left edge = [MoriSpacing.pageSide], minimum
/// height [MoriSpacing.pageHeaderHeight], title in the `pageTitle` style.
/// [trailing] is right-aligned for search/sort/actions. Screens must not pad
/// or offset this widget themselves — identical headers are the contract the
/// alignment test measures.
class MoriPageHeader extends StatelessWidget {
  const MoriPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        MoriSpacing.pageSide,
        MoriSpacing.contentVertical,
        MoriSpacing.pageSide,
        MoriSpacing.sectionGap,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: MoriSpacing.pageHeaderHeight,
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(title, style: MoriType.pageTitle(colors.onSurface)),
                  if (subtitle != null) ...<Widget>[
                    const SizedBox(height: MoriSpacing.xxs),
                    Text(
                      subtitle!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceMuted,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...<Widget>[
              const SizedBox(width: MoriSpacing.md),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

/// An all-caps section label ("CONTINUE READING") in the v2 section style.
class MoriSectionLabel extends StatelessWidget {
  const MoriSectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;
    return Text(
      text.toUpperCase(),
      style: MoriType.sectionLabel(colors.onSurfaceMuted),
    );
  }
}

/// Standard page layout: a header, then the body.
///
/// Every section uses the same gutters so switching tabs does not make the content
/// jump. Scrolling belongs to the body — a page whose content is a grid wants its own
/// scroll view, and one whose content is a single empty state does not want one at all.
class MoriPage extends StatelessWidget {
  const MoriPage({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.actions = const <Widget>[],
  });

  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        MoriPageHeader(
          title: title,
          subtitle: subtitle,
          trailing: actions.isEmpty
              ? null
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (final (index, action) in actions.indexed) ...<Widget>[
                      if (index > 0) const SizedBox(width: MoriSpacing.xs),
                      action,
                    ],
                  ],
                ),
        ),
        Expanded(child: child),
      ],
    );
  }
}

/// The `empty` state from `docs/DESIGN.md` §8, restyled for Visual language v2.
///
/// A continuous-corner icon tile, body copy with normal tracking (no positive
/// letter-spacing), and any action supplied by the caller as a `MoriButton`.
/// Deliberately centred rather than top-aligned: an empty collection surface
/// has one job, which is to explain itself and offer the next step.
class MoriEmptyState extends StatelessWidget {
  const MoriEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.mori;

    return Center(
      child: SingleChildScrollView(
        padding: MoriSpacing.contentPadding,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              DecoratedBox(
                decoration: MoriShape.decoration(
                  color: colors.accentSubtle,
                  radius: MoriRadii.xl,
                  side: BorderSide(color: colors.border),
                ),
                child: SizedBox(
                  width: 56,
                  height: 56,
                  child: Icon(icon, size: 26, color: colors.accent),
                ),
              ),
              const SizedBox(height: MoriSpacing.lg),
              Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: MoriSpacing.xs),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceMuted,
                  letterSpacing: 0,
                ),
              ),
              if (action != null) ...<Widget>[
                const SizedBox(height: MoriSpacing.xl),
                // The action slot owns the size contract: 20px side padding
                // and a 120px minimum, centred. MoriButton shrinks to its
                // label inside that minimum instead of filling the slot (an
                // expanding alignment used to stretch it to the full 380px).
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: MoriSpacing.lg,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 120),
                      child: action!,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
