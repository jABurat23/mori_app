import '../entities/chapter.dart';

/// Everything needed to attach a second source to a title already in the
/// library.
///
/// The title owns the source record; linking never creates a new library card.
/// Ids and timestamps are assigned by the repository, as with
/// `LibraryAddition`.
final class SourceLinkAddition {
  const SourceLinkAddition({
    required this.mangaId,
    required this.sourceId,
    required this.sourceMangaKey,
    this.sourceUrl,
    this.sourceTitle,
    this.chapters = const <ChapterDraft>[],
  });

  /// The existing title to attach the source to.
  final String mangaId;

  final String sourceId;

  /// The source's own key for this series.
  final String sourceMangaKey;

  final String? sourceUrl;

  /// Title as the source spells it.
  final String? sourceTitle;

  final List<ChapterDraft> chapters;
}
