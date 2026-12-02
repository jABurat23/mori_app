import 'dart:io';

import 'package:flutter_acrylic/flutter_acrylic.dart' as acrylic;

import '../../core/logging/app_logger.dart';
import '../../core/platform/windows_capabilities.dart';

/// How the window background behind the chrome is painted.
///
/// `docs/DESIGN.md` §5.2: translucency is chrome-only, and the Windows 10 fallback is a
/// solid colour rather than a cheaper blur.
enum WindowMaterial {
  /// Windows 11. The title bar is transparent and the sidebar is tinted over Mica.
  mica,

  /// Every chrome surface paints an opaque `surface` colour.
  solid;

  bool get isTranslucent => this == WindowMaterial.mica;
}

/// Applies and re-applies the window material.
///
/// Initialisation is deliberately split from [sync]: the effect is a per-window DWM
/// attribute, so it can only be set after the native window exists, and it must be
/// re-applied when the theme flips between light and dark.
///
/// Everything here is best-effort. A compositor that refuses the effect must degrade to
/// [WindowMaterial.solid], never to a transparent window with nothing behind it.
abstract final class MoriWindowMaterial {
  /// What the chrome is currently painted with. Read by the shell through
  /// `windowMaterialProvider`.
  static WindowMaterial active = WindowMaterial.solid;

  /// False in tests and on non-Windows hosts, so no platform channel is ever invoked
  /// from a widget test.
  static bool _enabled = false;

  static bool get isEnabled => _enabled;

  /// Resolves the material and applies it. Call once, after the native window exists
  /// and before it is shown, so the first frame is already correct.
  static Future<void> initialize({required bool isDark}) async {
    if (!WindowsCapabilities.isWindows) {
      active = WindowMaterial.solid;
      return;
    }

    active = WindowsCapabilities.supportsMica
        ? WindowMaterial.mica
        : WindowMaterial.solid;

    try {
      await acrylic.Window.initialize();
      _enabled = true;
    } catch (error, stackTrace) {
      AppLogger.log.warning(
        'Window material unavailable; falling back to solid chrome.',
        error,
        stackTrace,
      );
      active = WindowMaterial.solid;
      _enabled = false;
      return;
    }

    await sync(isDark: isDark);
  }

  /// Re-applies the current material. Safe to call before [initialize]; it no-ops.
  static Future<void> sync({required bool isDark}) async {
    if (!_enabled) {
      return;
    }
    try {
      switch (active) {
        case WindowMaterial.mica:
          await acrylic.Window.setEffect(
            effect: acrylic.WindowEffect.mica,
            dark: isDark,
          );
        case WindowMaterial.solid:
          await acrylic.Window.setEffect(effect: acrylic.WindowEffect.disabled);
      }
    } catch (error, stackTrace) {
      AppLogger.log.warning(
        'Failed to apply window material; falling back to solid chrome.',
        error,
        stackTrace,
      );
      active = WindowMaterial.solid;
    }
  }

  /// Test hook: forces a material without touching the platform channel.
  static void overrideForTesting(WindowMaterial material) {
    active = material;
    _enabled = false;
  }

  /// Test hook: forgets any applied state.
  static void reset() {
    active = WindowMaterial.solid;
    _enabled = false;
  }

  static bool get isSupportedHost => Platform.isWindows;
}
