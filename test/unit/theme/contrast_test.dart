import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mori/app/theme/color_tokens.dart';
import 'package:mori/app/theme/typography.dart';

/// Locks the contrast claims documented in `docs/DESIGN.md` §2.
///
/// If someone edits a palette value and quietly breaks accessibility, this fails.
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

void main() {
  group('light theme text contrast', () {
    const paper = MoriPalette.paper;

    test('Ink on Paper passes AA', () {
      expect(contrast(MoriPalette.forestInk, paper), greaterThanOrEqualTo(4.5));
    });

    test('Sage Ink on Paper passes AA', () {
      expect(contrast(MoriPalette.sageInk, paper), greaterThanOrEqualTo(4.5));
    });

    test('Terracotta Ink on Paper passes AA', () {
      expect(
        contrast(MoriPalette.terracottaInk, paper),
        greaterThanOrEqualTo(4.5),
      );
    });

    test('decorative tokens stay below AA so nobody uses them for text', () {
      expect(contrast(MoriPalette.sage, paper), lessThan(4.5));
      expect(contrast(MoriPalette.terracotta, paper), lessThan(4.5));
      expect(contrast(MoriPalette.stone, paper), lessThan(3.0));
    });
  });

  group('dark theme text contrast', () {
    const moss = MoriPalette.deepMoss;

    test('Warm Text on Deep Moss passes AA', () {
      expect(contrast(MoriPalette.warmText, moss), greaterThanOrEqualTo(4.5));
    });

    test('Muted Text on Deep Moss passes AA', () {
      expect(contrast(MoriPalette.mutedText, moss), greaterThanOrEqualTo(4.5));
    });

    test('Dark Accent on Deep Moss passes AA', () {
      expect(contrast(MoriPalette.darkAccent, moss), greaterThanOrEqualTo(4.5));
    });
  });

  test('caption size never drops below 12 logical pixels', () {
    expect(MoriType.captionSize, greaterThanOrEqualTo(12));
  });
}
