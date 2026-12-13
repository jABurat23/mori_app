import 'package:freezed_annotation/freezed_annotation.dart';

part 'refresh_result.freezed.dart';

/// Outcome of one local-library refresh pass.
@freezed
abstract class RefreshResult with _$RefreshResult {
  const factory RefreshResult({
    /// Linked local series considered in this pass.
    @Default(0) int linkedSeries,

    /// Series found on disk and synced (link status `ok`).
    @Default(0) int updatedSeries,

    /// Series whose folder is gone; their links are now `unavailable`.
    @Default(0) int unavailableSeries,

    /// Chapters inserted by the syncs of this pass.
    @Default(0) int insertedChapters,

    /// Chapters whose stored metadata changed.
    @Default(0) int updatedChapters,
  }) = _RefreshResult;
}
