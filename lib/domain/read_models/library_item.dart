import 'package:freezed_annotation/freezed_annotation.dart';

import '../entities/library_entry.dart';
import '../entities/manga.dart';

part 'library_item.freezed.dart';

/// A library row joined with its title metadata.
///
/// The UI needs both halves for every card; returning an entry alone would force
/// a second query per title.
@freezed
abstract class LibraryItem with _$LibraryItem {
  const factory LibraryItem({
    required Manga manga,
    required LibraryEntry entry,
  }) = _LibraryItem;
}
