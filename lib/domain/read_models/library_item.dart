import '../entities/library_entry.dart';
import '../entities/manga.dart';

/// A library row joined with its title metadata.
///
/// The UI needs both halves for every card; returning an entry alone would force
/// a second query per title.
final class LibraryItem {
  const LibraryItem({required this.manga, required this.entry});

  final Manga manga;
  final LibraryEntry entry;
}
