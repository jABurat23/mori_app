import 'package:freezed_annotation/freezed_annotation.dart';

import '../core/database/app_database.dart';

part 'startup_result.freezed.dart';

/// Why startup could not reach a usable database.
enum StartupFailureKind {
  /// The file on disk was written by a newer build.
  databaseTooNew,

  /// The file could not be opened or verified (corrupt, locked, permissions).
  cannotOpen,
}

/// A startup failure that the failure screen can explain.
@freezed
abstract class StartupFailure with _$StartupFailure {
  const factory StartupFailure({
    required StartupFailureKind kind,
    required String message,
    required String databasePath,
  }) = _StartupFailure;
}

/// The outcome of [prepareStartup] in `lib/app/bootstrap.dart`.
@freezed
sealed class StartupResult with _$StartupResult {
  const factory StartupResult.ready(AppDatabase database) = StartupReady;

  const factory StartupResult.failed(StartupFailure failure) = StartupFailed;
}
