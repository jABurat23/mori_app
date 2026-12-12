import 'package:freezed_annotation/freezed_annotation.dart';

part 'series_summary.freezed.dart';

/// One series as a source lists it, before its details are fetched.
@freezed
abstract class SeriesSummary with _$SeriesSummary {
  const factory SeriesSummary({
    /// The source's own key for this series (its `sourceMangaKey`).
    required String key,
    required String title,

    /// Absolute path of a local cover image, when the source can supply one.
    String? coverPath,
  }) = _SeriesSummary;
}
