import 'package:material_ui/material_ui.dart';

import 'color_tokens.dart';

/// Semantic colour roles for MORI.
///
/// Widgets read these through `Theme.of(context).extension<MoriColors>()!`.
/// Roles are named for meaning, never for paint — see `docs/DESIGN.md` §2.
@immutable
class MoriColors extends ThemeExtension<MoriColors> {
  const MoriColors({
    required this.surface,
    required this.surfaceRaised,
    required this.surfaceSunken,
    required this.surfaceHover,
    required this.surfaceSelected,
    required this.onSurface,
    required this.onSurfaceMuted,
    required this.onSurfaceSubtle,
    required this.accent,
    required this.onAccent,
    required this.accentSubtle,
    required this.border,
    required this.borderStrong,
    required this.focusRing,
    required this.danger,
    required this.onDanger,
    required this.shadow,
    required this.highlight,
  });

  final Color surface;
  final Color surfaceRaised;
  final Color surfaceSunken;
  final Color surfaceHover;
  final Color surfaceSelected;

  final Color onSurface;
  final Color onSurfaceMuted;
  final Color onSurfaceSubtle;

  final Color accent;
  final Color onAccent;
  final Color accentSubtle;

  final Color border;
  final Color borderStrong;
  final Color focusRing;

  final Color danger;
  final Color onDanger;

  /// Ink for layered elevation shadows. Always applied with an alpha.
  final Color shadow;

  /// Top-edge highlight used instead of a heavy shadow in dark sheets/cards.
  final Color highlight;

  static const light = MoriColors(
    surface: MoriPalette.paper,
    surfaceRaised: MoriPalette.whiteSurface,
    surfaceSunken: MoriPalette.linen,
    surfaceHover: MoriPalette.lightSurfaceHover,
    surfaceSelected: MoriPalette.lightSurfaceSelected,
    onSurface: MoriPalette.forestInk,
    onSurfaceMuted: MoriPalette.sageInk,
    onSurfaceSubtle: MoriPalette.lightOnSurfaceSubtle,
    accent: MoriPalette.sageInk,
    onAccent: MoriPalette.whiteSurface,
    accentSubtle: MoriPalette.lightAccentSubtle,
    border: MoriPalette.lightBorder,
    borderStrong: MoriPalette.stone,
    focusRing: MoriPalette.lightFocusRing,
    danger: MoriPalette.terracottaInk,
    onDanger: MoriPalette.whiteSurface,
    shadow: MoriPalette.lightShadow,
    highlight: MoriPalette.paper,
  );

  static const dark = MoriColors(
    surface: MoriPalette.deepMoss,
    surfaceRaised: MoriPalette.darkSurface,
    surfaceSunken: MoriPalette.darkSurfaceSunken,
    surfaceHover: MoriPalette.elevated,
    surfaceSelected: MoriPalette.darkSurfaceSelected,
    onSurface: MoriPalette.warmText,
    onSurfaceMuted: MoriPalette.mutedText,
    onSurfaceSubtle: MoriPalette.mutedText,
    accent: MoriPalette.darkAccent,
    onAccent: MoriPalette.deepMoss,
    accentSubtle: MoriPalette.elevated,
    border: MoriPalette.darkBorder,
    borderStrong: MoriPalette.darkBorderStrong,
    focusRing: MoriPalette.darkAccent,
    danger: MoriPalette.darkDanger,
    onDanger: MoriPalette.deepMoss,
    shadow: MoriPalette.darkShadow,
    highlight: MoriPalette.warmText,
  );

  @override
  MoriColors copyWith({
    Color? surface,
    Color? surfaceRaised,
    Color? surfaceSunken,
    Color? surfaceHover,
    Color? surfaceSelected,
    Color? onSurface,
    Color? onSurfaceMuted,
    Color? onSurfaceSubtle,
    Color? accent,
    Color? onAccent,
    Color? accentSubtle,
    Color? border,
    Color? borderStrong,
    Color? focusRing,
    Color? danger,
    Color? onDanger,
    Color? shadow,
    Color? highlight,
  }) {
    return MoriColors(
      surface: surface ?? this.surface,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      surfaceSunken: surfaceSunken ?? this.surfaceSunken,
      surfaceHover: surfaceHover ?? this.surfaceHover,
      surfaceSelected: surfaceSelected ?? this.surfaceSelected,
      onSurface: onSurface ?? this.onSurface,
      onSurfaceMuted: onSurfaceMuted ?? this.onSurfaceMuted,
      onSurfaceSubtle: onSurfaceSubtle ?? this.onSurfaceSubtle,
      accent: accent ?? this.accent,
      onAccent: onAccent ?? this.onAccent,
      accentSubtle: accentSubtle ?? this.accentSubtle,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      focusRing: focusRing ?? this.focusRing,
      danger: danger ?? this.danger,
      onDanger: onDanger ?? this.onDanger,
      shadow: shadow ?? this.shadow,
      highlight: highlight ?? this.highlight,
    );
  }

  @override
  MoriColors lerp(covariant MoriColors? other, double t) {
    if (other == null) {
      return this;
    }
    return MoriColors(
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceRaised: Color.lerp(surfaceRaised, other.surfaceRaised, t)!,
      surfaceSunken: Color.lerp(surfaceSunken, other.surfaceSunken, t)!,
      surfaceHover: Color.lerp(surfaceHover, other.surfaceHover, t)!,
      surfaceSelected: Color.lerp(surfaceSelected, other.surfaceSelected, t)!,
      onSurface: Color.lerp(onSurface, other.onSurface, t)!,
      onSurfaceMuted: Color.lerp(onSurfaceMuted, other.onSurfaceMuted, t)!,
      onSurfaceSubtle: Color.lerp(onSurfaceSubtle, other.onSurfaceSubtle, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      onAccent: Color.lerp(onAccent, other.onAccent, t)!,
      accentSubtle: Color.lerp(accentSubtle, other.accentSubtle, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      focusRing: Color.lerp(focusRing, other.focusRing, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      onDanger: Color.lerp(onDanger, other.onDanger, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
      highlight: Color.lerp(highlight, other.highlight, t)!,
    );
  }
}

/// Convenience accessor so widgets do not repeat the extension lookup.
extension MoriColorsX on ThemeData {
  MoriColors get mori => extension<MoriColors>()!;
}
