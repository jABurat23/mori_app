import 'package:freezed_annotation/freezed_annotation.dart';

part 'sync_result.freezed.dart';

/// Counts produced by a chapter sync.
///
/// `inserted` are chapters seen for the first time, `updated` are existing
/// chapters whose metadata changed, and `unchanged` are existing chapters whose
/// metadata matched the source. Every returned chapter still gets a fresh
/// `fetched_at`, even when it is counted as unchanged: the fetch happened.
@freezed
abstract class SyncResult with _$SyncResult {
  const SyncResult._();

  const factory SyncResult({
    @Default(0) int inserted,
    @Default(0) int updated,
    @Default(0) int unchanged,
  }) = _SyncResult;

  /// An empty result.
  ///
  /// Kept as a static factory so `SyncResult.empty()` keeps its old call
  /// shape; a Freezed primary constructor cannot also declare a second
  /// generative constructor.
  static SyncResult empty() => const SyncResult();

  /// Number of chapters in the source's current list.
  int get total => inserted + updated + unchanged;
}
