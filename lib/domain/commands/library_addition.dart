import '../entities/chapter.dart';
import '../enums/library_status.dart';
import '../enums/manga_status.dart';

/// Everything needed to add a title to the library for the first time.
///
/// Ids and timestamps are assigned by the repository, not the caller, so the
/// add path has one source of truth for UUIDv7 ids and clock values.
final class LibraryAddition {
  const LibraryAddition({
    required this.title,
    required this.sourceId,
    required this.sourceMangaKey,
    this.altTitles = const <String>[],
    this.description,
    this.author,
    this.artist,
    this.genres = const <String>[],
    this.mangaStatus = MangaStatus.unknown,
    this.year,
    this.coverPath,
    this.coverUrl,
    this.coverColor,
    this.sourceUrl,
    this.sourceTitle,
    this.chapters = const <ChapterDraft>[],
    this.libraryStatus = LibraryStatus.planToRead,
    this.isFavorite = false,
    this.notes,
  });

  final String title;
  final String sourceId;

  /// The source's key for this series.
  final String sourceMangaKey;

  final List<String> altTitles;
  final String? description;
  final String? author;
  final String? artist;
  final List<String> genres;
  final MangaStatus mangaStatus;
  final int? year;
  final String? coverPath;
  final String? coverUrl;
  final int? coverColor;
  final String? sourceUrl;
  final String? sourceTitle;
  final List<ChapterDraft> chapters;
  final LibraryStatus libraryStatus;
  final bool isFavorite;
  final String? notes;
}
