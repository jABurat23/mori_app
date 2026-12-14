import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Debug-only theme override: `--dart-define=MORI_THEME=light|dark|system`.
///
/// Release builds always start in [ThemeMode.system] — the define is compiled
/// out with the rest of the debug tooling (`kDebugMode` guard), exactly like
/// the demo-data seed in `lib/dev/demo_data.dart`.
const String _themeDefine = String.fromEnvironment('MORI_THEME');

/// The startup theme mode, honouring the debug define when present.
ThemeMode get initialThemeMode {
  if (!kDebugMode) {
    return ThemeMode.system;
  }
  return switch (_themeDefine) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
}

/// Holds the user's theme preference.
///
/// Persistence arrives with the settings table in `docs/DATABASE.md`; until then the
/// preference lives for the session only. In debug builds the `MORI_THEME`
/// define chooses the starting mode so both themes can be inspected.
class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => initialThemeMode;

  void setMode(ThemeMode mode) {
    state = mode;
  }
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);
