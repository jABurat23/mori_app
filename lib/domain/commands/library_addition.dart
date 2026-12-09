import 'package:freezed_annotation/freezed_annotation.dart';

import '../entities/chapter.dart';
import '../enums/library_status.dart';
import '../enums/manga_status.dart';

part 'library_addition.freezed.dart';

/// Everything needed to add a title to the library for the first time.
///
/// Ids and timestamps are assigned by the repository, not the caller, so the
/// add path has one source of truth for UUIDv7 ids and clock values.
@freezed
abstract class LibraryAddition with _$LibraryAddition {
  const factory LibraryAddition({
    required String title,
    required String sourceId,

    /// The source's key for this series.
    required String sourceMangaKey,
    @Default(<String>[]) List<String> altTitles,
    String? description,
    String? author,
    String? artist,
    @Default(<String>[]) List<String> genres,
    @Default(MangaStatus.unknown) MangaStatus mangaStatus,
    int? year,
    String? coverPath,
    String? coverUrl,
    int? coverColor,
    String? sourceUrl,
    String? sourceTitle,
    @Default(<ChapterDraft>[]) List<ChapterDraft> chapters,
    @Default(LibraryStatus.planToRead) LibraryStatus libraryStatus,
    @Default(false) bool isFavorite,
    String? notes,
  }) = _LibraryAddition;
}
