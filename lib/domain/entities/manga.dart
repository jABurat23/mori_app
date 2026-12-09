import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums/manga_status.dart';

part 'manga.freezed.dart';

/// The user's canonical title, snapshotted at add-time.
///
/// Domain entities are immutable and pure: no Flutter, Drift or Dio imports
/// (rule in `AGENTS.md` A4). Timestamps are UTC.
@freezed
abstract class Manga with _$Manga {
  const factory Manga({
    /// MORI id (UUIDv7 text). Never a remote id.
    required String id,
    required String title,
    @Default(<String>[]) List<String> altTitles,
    String? description,
    String? author,
    String? artist,
    @Default(<String>[]) List<String> genres,
    @Default(MangaStatus.unknown) MangaStatus status,
    int? year,

    /// Local cover file, downloaded at add-time.
    String? coverPath,

    /// Remote fallback only; may expire.
    String? coverUrl,

    /// Dominant ARGB colour, for placeholder tinting.
    int? coverColor,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) = _Manga;
}
