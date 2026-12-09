import 'package:freezed_annotation/freezed_annotation.dart';

import '../entities/chapter.dart';

part 'source_link_addition.freezed.dart';

/// Everything needed to attach a second source to a title already in the
/// library.
///
/// The title owns the source record; linking never creates a new library card.
/// Ids and timestamps are assigned by the repository, as with
/// `LibraryAddition`.
@freezed
abstract class SourceLinkAddition with _$SourceLinkAddition {
  const factory SourceLinkAddition({
    /// The existing title to attach the source to.
    required String mangaId,
    required String sourceId,

    /// The source's own key for this series.
    required String sourceMangaKey,
    String? sourceUrl,

    /// Title as the source spells it.
    String? sourceTitle,
    @Default(<ChapterDraft>[]) List<ChapterDraft> chapters,
  }) = _SourceLinkAddition;
}
