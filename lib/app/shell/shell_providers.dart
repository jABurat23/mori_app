import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'window_material.dart';

/// The window material chosen at startup.
///
/// Overridden in widget tests with `WindowMaterial.solid` so no platform channel is
/// touched. Read-only: the material is decided once, in `bootstrap()`.
final windowMaterialProvider = Provider<WindowMaterial>(
  (ref) => MoriWindowMaterial.active,
);
