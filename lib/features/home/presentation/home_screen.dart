import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/app/theme/mori_colors.dart';
import 'package:mori/app/theme/motion.dart';
import 'package:mori/app/theme/radii.dart';
import 'package:mori/app/theme/spacing.dart';
import 'package:mori/app/theme/theme_mode.dart';

/// Provisional home screen.
///
/// This exists to prove the theme, the provider graph, and the window actually work.
/// It is replaced by the real shell (sidebar + content) in 0.3.0, so it deliberately
/// contains no product UI.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = theme.mori;
    final mode = ref.watch(themeModeProvider);

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: MoriSpacing.contentPadding,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'MORI',
                  style: theme.textTheme.displayLarge?.copyWith(
                    letterSpacing: 6,
                  ),
                ),
                const SizedBox(height: MoriSpacing.xs),
                Text(
                  'Your library. Your pace.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceMuted,
                  ),
                ),
                const SizedBox(height: MoriSpacing.xxl),
                _ModeSelector(
                  current: mode,
                  onChanged: (next) =>
                      ref.read(themeModeProvider.notifier).setMode(next),
                ),
                const SizedBox(height: MoriSpacing.xxl),
                _PalettePreview(colors: colors),
                const SizedBox(height: MoriSpacing.xxl),
                Text(
                  'Foundation build · shell arrives in 0.3.0',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceSubtle,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

const List<(ThemeMode, String)> _modeLabels = <(ThemeMode, String)>[
  (ThemeMode.system, 'System'),
  (ThemeMode.light, 'Light'),
  (ThemeMode.dark, 'Dark'),
];

class _ModeSelector extends StatelessWidget {
  const _ModeSelector({required this.current, required this.onChanged});

  final ThemeMode current;
  final ValueChanged<ThemeMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final (index, entry) in _modeLabels.indexed) ...<Widget>[
          if (index > 0) const SizedBox(width: MoriSpacing.xs),
          _ModeChip(
            label: entry.$2,
            selected: current == entry.$1,
            onTap: () => onChanged(entry.$1),
          ),
        ],
      ],
    );
  }
}

class _ModeChip extends StatefulWidget {
  const _ModeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_ModeChip> createState() => _ModeChipState();
}

class _ModeChipState extends State<_ModeChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.mori;

    final Color background;
    if (widget.selected) {
      background = colors.accent;
    } else if (_hovered) {
      background = colors.surfaceHover;
    } else {
      background = Colors.transparent;
    }

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: MoriMotion.control,
          curve: MoriMotion.standard,
          padding: const EdgeInsets.symmetric(
            horizontal: MoriSpacing.md,
            vertical: MoriSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: background,
            borderRadius: MoriRadii.mdAll,
            border: Border.all(
              color: widget.selected ? colors.accent : colors.border,
            ),
          ),
          child: Text(
            widget.label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: widget.selected ? colors.onAccent : colors.onSurfaceMuted,
            ),
          ),
        ),
      ),
    );
  }
}

class _PalettePreview extends StatelessWidget {
  const _PalettePreview({required this.colors});

  final MoriColors colors;

  @override
  Widget build(BuildContext context) {
    final swatches = <(String, Color)>[
      ('surface', colors.surface),
      ('raised', colors.surfaceRaised),
      ('accent', colors.accent),
      ('selected', colors.surfaceSelected),
      ('border', colors.border),
      ('danger', colors.danger),
    ];

    return Wrap(
      spacing: MoriSpacing.sm,
      runSpacing: MoriSpacing.sm,
      alignment: WrapAlignment.center,
      children: <Widget>[
        for (final (name, color) in swatches)
          _Swatch(name: name, color: color, borderColor: colors.border),
      ],
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.name,
    required this.color,
    required this.borderColor,
  });

  final String name;
  final Color color;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 80,
          height: 44,
          decoration: BoxDecoration(
            color: color,
            borderRadius: MoriRadii.smAll,
            border: Border.all(color: borderColor),
          ),
        ),
        const SizedBox(height: MoriSpacing.xxs),
        Text(
          name,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.mori.onSurfaceSubtle,
          ),
        ),
      ],
    );
  }
}
