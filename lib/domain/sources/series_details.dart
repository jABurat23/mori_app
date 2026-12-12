import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums/manga_status.dart';

part 'series_details.freezed.dart';

/// Full metadata for one series, as a source reports it.
///
/// This mirrors the snapshotted columns of `manga` (`docs/DATABASE.md` §3.1):
/// the import service copies these fields into a `LibraryAddition` and never
/// re-reads the source for them afterwards.
@freezed
abstract class SeriesDetails with _$SeriesDetails {
  const factory SeriesDetails({
    /// The source's own key for this series (its `sourceMangaKey`).
    required String key,

    /// Title as the source spells it. For the local source this is the folder
    /// name; a differing ComicInfo `Series` becomes an alt title instead.
    required String title,
    @Default(<String>[]) List<String> altTitles,
    String? description,
    String? author,
    String? artist,
    @Default(<String>[]) List<String> genres,
    @Default(MangaStatus.unknown) MangaStatus status,
    int? year,

    /// Absolute path of a local cover image, when one exists loose on disk.
    /// `null` when the cover must come from a chapter's first page instead;
    /// adapters expose that through their own cover-bytes path.
    String? coverPath,
  }) = _SeriesDetails;
}
