import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/app/theme/color_tokens.dart';
import 'package:mori/app/theme/mori_colors.dart';
import 'package:mori/app/theme/typography.dart';

/// Locks the contrast claims documented in `docs/DESIGN.md` §2 and Visual
/// language v2.
///
/// Every foreground/background pair a v2 component actually paints text on is
/// checked in BOTH themes (≥4.5:1), and every focus-ring boundary pair is
/// checked at ≥3:1. If someone edits a palette value and quietly breaks
/// accessibility, this fails.
double _luminance(Color color) {
  double channel(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(color.r) +
      0.7152 * channel(color.g) +
      0.0722 * channel(color.b);
}

double contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  final lighter = math.max(la, lb);
  final darker = math.min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}

typedef _Pair = ({
  String name,
  Color Function(MoriColors) fg,
  Color Function(MoriColors) bg,
  double min,
});

void _checkTheme(String themeName, MoriColors colors, List<_Pair> pairs) {
  group(themeName, () {
    for (final pair in pairs) {
      test('${pair.name} passes ${pair.min}:1', () {
        final ratio = contrast(pair.fg(colors), pair.bg(colors));
        expect(
          ratio,
          greaterThanOrEqualTo(pair.min),
          reason: '${pair.name} measured ${ratio.toStringAsFixed(2)}:1',
        );
      });
    }
  });
}

void main() {
  // Text pairs a v2 component can paint: primary/muted/subtle text on every
  // fill it sits on, accent text, and text on filled accent/danger buttons.
  const textPairs = <_Pair>[
    (name: 'onSurface on surface', fg: _on, bg: _surface, min: 4.5),
    (name: 'onSurface on surfaceRaised', fg: _on, bg: _raised, min: 4.5),
    (name: 'onSurface on surfaceSunken', fg: _on, bg: _sunken, min: 4.5),
    (name: 'onSurface on surfaceHover', fg: _on, bg: _hover, min: 4.5),
    (name: 'onSurface on surfaceSelected', fg: _on, bg: _selected, min: 4.5),
    (name: 'onSurface on accentSubtle', fg: _on, bg: _accentSubtle, min: 4.5),
    (name: 'onSurfaceMuted on surface', fg: _muted, bg: _surface, min: 4.5),
    (
      name: 'onSurfaceMuted on surfaceRaised',
      fg: _muted,
      bg: _raised,
      min: 4.5,
    ),
    (
      name: 'onSurfaceMuted on surfaceSunken',
      fg: _muted,
      bg: _sunken,
      min: 4.5,
    ),
    (name: 'onSurfaceMuted on surfaceHover', fg: _muted, bg: _hover, min: 4.5),
    (
      name: 'onSurfaceMuted on surfaceSelected',
      fg: _muted,
      bg: _selected,
      min: 4.5,
    ),
    (
      name: 'onSurfaceMuted on accentSubtle',
      fg: _muted,
      bg: _accentSubtle,
      min: 4.5,
    ),
    (name: 'onSurfaceSubtle on surface', fg: _subtle, bg: _surface, min: 4.5),
    (
      name: 'onSurfaceSubtle on surfaceRaised',
      fg: _subtle,
      bg: _raised,
      min: 4.5,
    ),
    (
      name: 'onSurfaceSubtle on surfaceSunken',
      fg: _subtle,
      bg: _sunken,
      min: 4.5,
    ),
    (name: 'accent on surface', fg: _accent, bg: _surface, min: 4.5),
    (name: 'accent on surfaceRaised', fg: _accent, bg: _raised, min: 4.5),
    (name: 'accent on surfaceSunken', fg: _accent, bg: _sunken, min: 4.5),
    (name: 'accent on accentSubtle', fg: _accent, bg: _accentSubtle, min: 4.5),
    (name: 'onAccent on accent', fg: _onAccent, bg: _accent, min: 4.5),
    (name: 'danger on surface', fg: _danger, bg: _surface, min: 4.5),
    (name: 'danger on surfaceRaised', fg: _danger, bg: _raised, min: 4.5),
    (name: 'onDanger on danger', fg: _onDanger, bg: _danger, min: 4.5),
  ];

  // Boundary pairs: the focus ring is the one boundary every control relies
  // on, so it must clear 3:1 against every fill it can be drawn over.
  const boundaryPairs = <_Pair>[
    (name: 'focusRing on surface', fg: _ring, bg: _surface, min: 3.0),
    (name: 'focusRing on surfaceRaised', fg: _ring, bg: _raised, min: 3.0),
    (name: 'focusRing on surfaceSunken', fg: _ring, bg: _sunken, min: 3.0),
    (name: 'focusRing on surfaceHover', fg: _ring, bg: _hover, min: 3.0),
    (name: 'focusRing on surfaceSelected', fg: _ring, bg: _selected, min: 3.0),
    (name: 'focusRing on accentSubtle', fg: _ring, bg: _accentSubtle, min: 3.0),
  ];

  _checkTheme('light theme', MoriColors.light, [
    ...textPairs,
    ...boundaryPairs,
  ]);
  _checkTheme('dark theme', MoriColors.dark, [...textPairs, ...boundaryPairs]);

  group('decorative palette tokens stay non-text', () {
    final paper = MoriPalette.paper;

    test('Sage and Terracotta stay below AA so nobody uses them for text', () {
      expect(contrast(MoriPalette.sage, paper), lessThan(4.5));
      expect(contrast(MoriPalette.terracotta, paper), lessThan(4.5));
      expect(contrast(MoriPalette.stone, paper), lessThan(3.0));
    });

    test('documented palette ratios still hold on Paper', () {
      expect(contrast(MoriPalette.forestInk, paper), greaterThanOrEqualTo(9.5));
      expect(contrast(MoriPalette.sageInk, paper), greaterThanOrEqualTo(5.0));
      expect(
        contrast(MoriPalette.terracottaInk, paper),
        greaterThanOrEqualTo(4.5),
      );
    });
  });

  group('type tokens', () {
    test('caption size never drops below 12 logical pixels', () {
      expect(MoriType.captionSize, greaterThanOrEqualTo(12));
    });

    test('body and caption carry normal tracking', () {
      final theme = MoriType.textTheme(MoriPalette.forestInk);
      expect(theme.bodySmall!.letterSpacing, 0);
      expect(theme.bodyMedium!.letterSpacing, 0);
      expect(theme.labelSmall!.letterSpacing, 0);
    });

    test('only the section label keeps positive tracking', () {
      final label = MoriType.sectionLabel(MoriPalette.forestInk);
      expect(label.letterSpacing, greaterThan(0));
      expect(label.fontWeight, FontWeight.w600);
    });
  });
}

Color _on(MoriColors c) => c.onSurface;
Color _muted(MoriColors c) => c.onSurfaceMuted;
Color _subtle(MoriColors c) => c.onSurfaceSubtle;
Color _accent(MoriColors c) => c.accent;
Color _onAccent(MoriColors c) => c.onAccent;
Color _danger(MoriColors c) => c.danger;
Color _onDanger(MoriColors c) => c.onDanger;
Color _ring(MoriColors c) => c.focusRing;
Color _surface(MoriColors c) => c.surface;
Color _raised(MoriColors c) => c.surfaceRaised;
Color _sunken(MoriColors c) => c.surfaceSunken;
Color _hover(MoriColors c) => c.surfaceHover;
Color _selected(MoriColors c) => c.surfaceSelected;
Color _accentSubtle(MoriColors c) => c.accentSubtle;
