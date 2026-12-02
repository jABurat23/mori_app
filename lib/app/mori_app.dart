import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'router/app_router.dart';
import 'theme/app_theme.dart';
import 'theme/theme_mode.dart';

/// Root widget. Owns theme selection and the router; nothing else lives here.
class MoriApp extends ConsumerWidget {
  const MoriApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'MORI',
      debugShowCheckedModeBanner: false,
      theme: MoriTheme.light(),
      darkTheme: MoriTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
