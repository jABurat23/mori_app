import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/l10n/mori_strings.dart';
import '../shared/widgets/mori_button.dart';
import 'startup_result.dart';
import 'theme/app_theme.dart';
import 'theme/mori_colors.dart';
import 'theme/spacing.dart';

/// The app shown when the database cannot be opened.
///
/// Deliberately small: no router, no repositories and no database. MaterialApp is
/// built here (rather than [MoriApp]) because the failure path has no providers to
/// read and must be able to render before any of them exist.
class StartupFailureApp extends StatelessWidget {
  const StartupFailureApp({super.key, required this.failure});

  final StartupFailure failure;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: MoriStrings.appName,
      debugShowCheckedModeBanner: false,
      theme: MoriTheme.light(),
      darkTheme: MoriTheme.dark(),
      home: StartupFailureScreen(failure: failure),
    );
  }
}

/// The failure screen body, split out so widget tests can pump it at a chosen
/// text scale without rebuilding the app shell.
class StartupFailureScreen extends StatelessWidget {
  const StartupFailureScreen({super.key, required this.failure, this.onQuit});

  final StartupFailure failure;

  /// Defaults to exiting the process; tests pass a no-op.
  final VoidCallback? onQuit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.mori;

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: MoriSpacing.contentPadding,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  MoriStrings.startupFailureTitle,
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: MoriSpacing.md),
                Text(failure.message, style: theme.textTheme.bodyMedium),
                const SizedBox(height: MoriSpacing.xl),
                Text(
                  MoriStrings.startupDatabasePathLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceMuted,
                  ),
                ),
                const SizedBox(height: MoriSpacing.xxs),
                SelectableText(
                  failure.databasePath,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: colors.onSurface,
                  ),
                ),
                const SizedBox(height: MoriSpacing.xl),
                Wrap(
                  spacing: MoriSpacing.xs,
                  runSpacing: MoriSpacing.xs,
                  children: <Widget>[
                    MoriButton(
                      label: MoriStrings.copyPath,
                      tone: MoriButtonTone.primary,
                      onPressed: _copyPath,
                    ),
                    MoriButton(
                      label: MoriStrings.quit,
                      onPressed: onQuit ?? () => exit(0),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _copyPath() {
    unawaited(Clipboard.setData(ClipboardData(text: failure.databasePath)));
  }
}
