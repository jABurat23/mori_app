import 'package:material_ui/material_ui.dart';

import '../../app/theme/mori_colors.dart';
import '../../app/theme/radii.dart';
import '../../app/theme/spacing.dart';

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
    final theme = Theme.of(context);
    final colors = theme.mori;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            MoriSpacing.contentHorizontal,
            MoriSpacing.contentVertical,
            MoriSpacing.contentHorizontal,
            MoriSpacing.xl,
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(title, style: theme.textTheme.headlineMedium),
                    if (subtitle != null) ...<Widget>[
                      const SizedBox(height: MoriSpacing.xxs),
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (actions.isNotEmpty) ...<Widget>[
                const SizedBox(width: MoriSpacing.md),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    for (final (index, action) in actions.indexed) ...<Widget>[
                      if (index > 0) const SizedBox(width: MoriSpacing.xs),
                      action,
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}

/// The `empty` state from `docs/DESIGN.md` §8.
///
/// Deliberately centred rather than top-aligned: an empty collection surface has one job,
/// which is to explain itself and offer the next step.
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
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: colors.accentSubtle,
                  borderRadius: MoriRadii.xlAll,
                  border: Border.all(color: colors.border),
                ),
                child: Icon(icon, size: 26, color: colors.accent),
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
                ),
              ),
              if (action != null) ...<Widget>[
                const SizedBox(height: MoriSpacing.xl),
                action!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
