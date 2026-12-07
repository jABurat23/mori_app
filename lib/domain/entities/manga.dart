import '../enums/manga_status.dart';

/// The user's canonical title, snapshotted at add-time.
///
/// Domain entities are immutable and pure: no Flutter, Drift or Dio imports
/// (rule in `AGENTS.md` A4). Timestamps are UTC.
final class Manga {
  const Manga({
    required this.id,
    required this.title,
    this.altTitles = const <String>[],
    this.description,
    this.author,
    this.artist,
    this.genres = const <String>[],
    this.status = MangaStatus.unknown,
    this.year,
    this.coverPath,
    this.coverUrl,
    this.coverColor,
    required this.createdAt,
    required this.updatedAt,
  });

  /// MORI id (UUIDv7 text). Never a remote id.
  final String id;

  final String title;
  final List<String> altTitles;
  final String? description;
  final String? author;
  final String? artist;
  final List<String> genres;
  final MangaStatus status;
  final int? year;

  /// Local cover file, downloaded at add-time.
  final String? coverPath;

  /// Remote fallback only; may expire.
  final String? coverUrl;

  /// Dominant ARGB colour, for placeholder tinting.
  final int? coverColor;

  final DateTime createdAt;
  final DateTime updatedAt;
}
