import 'package:freezed_annotation/freezed_annotation.dart';

part 'sweep_result.freezed.dart';

/// What one fetch-cache sweep removed, by pass.
///
/// The passes run in a fixed order (`docs/DATABASE.md` §3.11): expired rows,
/// orphan files, dangling rows, then size eviction. [bytesFreed] counts the
/// bytes of every file and inline body the sweep removed.
@freezed
abstract class SweepResult with _$SweepResult {
  const factory SweepResult({
    @Default(0) int expiredRows,
    @Default(0) int orphanFiles,
    @Default(0) int danglingRows,
    @Default(0) int evictedRows,
    @Default(0) int bytesFreed,
  }) = _SweepResult;
}
