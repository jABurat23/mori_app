import 'package:freezed_annotation/freezed_annotation.dart';

part 'add_series_result.freezed.dart';

/// Outcome of importing one series into the library.
@freezed
abstract class AddSeriesResult with _$AddSeriesResult {
  const factory AddSeriesResult({
    /// The new title's MORI id.
    required String mangaId,

    /// Existing library titles whose normalised title matches the imported
    /// series. The add still proceeds; these are merge candidates for the
    /// user to confirm later, never a reason to silently skip the import.
    @Default(<String>[]) List<String> possibleDuplicateIds,
  }) = _AddSeriesResult;
}
