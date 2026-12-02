import 'dart:io';

/// Which Windows shell features this machine can actually render.
///
/// `docs/DESIGN.md` §5.2 makes translucency conditional on the OS build, and the
/// condition matters in both directions: asking for Mica on a build that cannot paint
/// it leaves the window transparent with nothing behind the chrome, which looks broken
/// rather than merely plain.
///
/// Dart reports the version as `"Windows 11 Home" 10.0 (Build 26300)`, so the build
/// number is parsed out of that string rather than read from the registry.
abstract final class WindowsCapabilities {
  /// Build number of the host OS, or `null` when it cannot be parsed.
  static final int? build = _parseBuild(Platform.operatingSystemVersion);

  static bool get isWindows => Platform.isWindows;

  /// Windows 11 (build 22000+) can paint Mica behind the client area.
  ///
  /// Unknown build numbers are treated as unsupported: a solid window is a safe
  /// default, a transparent one is not.
  static bool get supportsMica => isWindows && (build ?? 0) >= 22000;

  /// Build 22523+ uses `SYSTEMBACKDROP_TYPE` rather than the legacy Mica attribute.
  /// Exposed for diagnostics only; `flutter_acrylic` picks the path itself.
  static bool get usesSystemBackdrop => isWindows && (build ?? 0) >= 22523;

  static int? _parseBuild(String version) {
    final match = RegExp(r'Build\s+(\d+)').firstMatch(version);
    final digits = match?.group(1);
    return digits == null ? null : int.tryParse(digits);
  }
}
