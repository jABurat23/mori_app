import 'package:material_ui/material_ui.dart';

import 'mori_colors.dart';
import 'mori_shape.dart';
import 'radii.dart';
import 'typography.dart';

/// Builds MORI's [ThemeData] from the semantic tokens.
///
/// No colour, radius, or font size is defined here that is not already a token in
/// `docs/DESIGN.md`. Material's default component styling is deliberately overridden so
/// nothing looks like a stock Flutter app.
abstract final class MoriTheme {
  static ThemeData light() => _build(Brightness.light, MoriColors.light);

  static ThemeData dark() => _build(Brightness.dark, MoriColors.dark);

  static ThemeData _build(Brightness brightness, MoriColors colors) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: colors.accent,
          brightness: brightness,
        ).copyWith(
          primary: colors.accent,
          onPrimary: colors.onAccent,
          secondary: colors.accent,
          onSecondary: colors.onAccent,
          error: colors.danger,
          onError: colors.onDanger,
          surface: colors.surface,
          onSurface: colors.onSurface,
          onSurfaceVariant: colors.onSurfaceMuted,
          surfaceContainerHighest: colors.surfaceRaised,
          outline: colors.border,
          outlineVariant: colors.borderStrong,
        );

    final textTheme = MoriType.textTheme(colors.onSurface);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      textTheme: textTheme,
      scaffoldBackgroundColor: colors.surface,
      canvasColor: colors.surface,
      dividerColor: colors.border,
      dividerTheme: DividerThemeData(
        color: colors.border,
        thickness: 1,
        space: 1,
      ),
      focusColor: colors.focusRing,
      hoverColor: colors.surfaceHover,
      highlightColor: Colors.transparent,
      splashFactory: NoSplash.splashFactory,
      iconTheme: IconThemeData(color: colors.onSurfaceMuted, size: 20),
      extensions: <ThemeExtension<dynamic>>[colors],
      visualDensity: VisualDensity.standard,
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 400),
        decoration: MoriShape.decoration(
          color: colors.surfaceRaised,
          radius: MoriRadii.sm,
          side: BorderSide(color: colors.border),
        ),
        textStyle: textTheme.labelSmall?.copyWith(color: colors.onSurface),
      ),
    );
  }
}
