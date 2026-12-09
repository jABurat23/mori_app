import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums/library_status.dart';

part 'library_entry.freezed.dart';

/// One library card. The library is a set of titles, not source entries, so
/// there is exactly one row per [mangaId] (`docs/DATABASE.md` A3.6).
@freezed
abstract class LibraryEntry with _$LibraryEntry {
  const factory LibraryEntry({
    required String mangaId,
    @Default(LibraryStatus.planToRead) LibraryStatus status,
    @Default(false) bool isFavorite,

    /// Manual ordering; `null` means automatic.
    int? sortOrder,
    String? notes,
    required DateTime addedAt,
    DateTime? lastReadAt,
  }) = _LibraryEntry;
}
