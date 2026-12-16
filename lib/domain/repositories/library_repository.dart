import '../commands/library_addition.dart';
import '../commands/source_link_addition.dart';
import '../entities/chapter.dart';
import '../entities/manga_source.dart';
import '../enums/library_sort.dart';
import '../enums/library_status.dart';
import '../enums/manga_source_status.dart';
import '../read_models/library_card_stats.dart';
import '../read_models/library_item.dart';

/// Library reads and writes.
///
/// The library is a set of titles, so every method is keyed on `mangaId`, not on
/// a source record.
abstract interface class LibraryRepository {
  /// Library cards, ordered by [sort].
  ///
  /// [sort] defaults to newest activity first (`recentlyRead`). [status]
  /// filters by shelf; [favoritesOnly] keeps favourites.
  Stream<List<LibraryItem>> watchLibrary({
    LibraryStatus? status,
    bool favoritesOnly = false,
    LibrarySort sort = LibrarySort.recentlyRead,
  });

  /// Titles whose indexed text matches [query], best match first.
  ///
  /// [query] is free text from the search box: it is escaped for FTS5, so
  /// operators and punctuation cannot change the query's meaning. A query with
  /// no searchable token returns an empty list without touching the database.
  /// Only titles that are in the library are returned, at most [limit] of them.
  Future<List<LibraryItem>> search(String query, {int limit = 50});

  /// Rewrites the manual order so [mangaIdsInOrder] sits at positions 0..n-1.
  ///
  /// All changes happen in one transaction. Throws `EntityNotFoundException`
  /// and writes nothing when any id has no library entry.
  ///
  /// Ids not in the list keep their previous `sort_order`; they are neither
  /// reset nor renumbered. The UI should pass the full visible order so the
  /// positions stay dense.
  Future<void> reorder(List<String> mangaIdsInOrder);

  /// Per-title chapter counts, keyed by manga id.
  ///
  /// One reactive query over `manga_sources`, `chapters` and `chapter_state`.
  /// Each title is counted from its **primary link** — the link with the most
  /// chapters, ties broken by the smallest link id — because a title followed
  /// on two sources does not have twice as many chapters. Titles with no links
  /// or no chapters are absent (or zero-valued) rather than guessed.
  ///
  /// The stream re-emits when any of those tables changes, so read marks and
  /// progress refresh every card without a manual reload.
  Stream<Map<String, LibraryCardStats>> watchCardStats();

  /// Every source link of a title, stable order by link id.
  ///
  /// The sources dialog uses this for the list and for the chapter count each
  /// link shows. It does not join the `sources` table: the caller resolves the
  /// adapter display name through [SourceRepository].
  Stream<List<MangaSource>> watchLinks(String mangaId);

  /// The `sourceMangaKey`s already linked for [sourceId], re-emitted on every
  /// change to that source's links.
  ///
  /// Browse uses it to badge a series as "In library" without loading every
  /// library title. A key is present only while its link exists; unlinking (or
  /// removing the title) removes it from the next emission.
  Stream<Set<String>> watchLinkedKeys(String sourceId);

  /// The first unread chapter of a title's primary link, or `null` when the
  /// title has no chapters or none is unread.
  ///
  /// Used when a card is activated without a Continue Reading entry (a title
  /// that has never been opened). Ordering follows the primary link's own
  /// numbers, with unparsed numbers last.
  Future<Chapter?> firstUnreadChapter(String mangaId);

  /// One card, or `null` when the title is not in the library.
  Future<LibraryItem?> find(String mangaId);

  /// Adds a new title, its first source record, its chapters and its library
  /// entry in one transaction.
  ///
  /// Throws [LibraryEntryExistsException] when the source record already
  /// belongs to a title.
  Future<LibraryItem> add(LibraryAddition addition);

  /// Attaches another source to an existing title and syncs its chapters.
  ///
  /// Idempotent for the same `(mangaId, sourceId, sourceMangaKey)`: it refreshes
  /// the link's `sourceUrl`/`sourceTitle`, re-runs the chapter sync and returns
  /// the same record, never creating a second one. Throws
  /// [LibraryEntryExistsException] when the source record already belongs to a
  /// different title.
  Future<MangaSource> linkSource(SourceLinkAddition addition);

  /// Detaches one source from its title and erases everything that hangs off
  /// that link.
  ///
  /// Erases that source's chapters, reading progress and bookmarks. The UI MUST
  /// confirm. Other links of the title are untouched. Removing the last link
  /// leaves a title with nothing to read; the UI should offer remove() instead.
  /// Throws `EntityNotFoundException` when the link does not exist.
  Future<void> unlinkSource(String mangaSourceId);

  /// Sets one link's health (`ok`/`stale`/`unavailable`) without touching
  /// its chapters. Transactional; throws `EntityNotFoundException` for an
  /// unknown link.
  Future<void> setLinkStatus(String mangaSourceId, MangaSourceStatus status);

  /// Sets (or clears) the snapshotted local cover file of a title.
  ///
  /// The Local Files import attaches the copied cover right after the add
  /// commits, because the repository assigns the manga id the cover file is
  /// named after. Throws `EntityNotFoundException` when absent.
  Future<void> setCoverPath(String mangaId, String? coverPath);

  /// Changes the shelf. Throws `EntityNotFoundException` when absent.
  Future<void> updateStatus(String mangaId, LibraryStatus status);

  /// Sets or clears the favourite flag.
  Future<void> setFavorite(String mangaId, {required bool isFavorite});

  /// Sets or clears the manual order (`null` returns to automatic).
  Future<void> setSortOrder(String mangaId, int? sortOrder);

  /// Sets or clears the private note.
  Future<void> setNotes(String mangaId, String? notes);

  /// Removes the title and, by cascade, its source records, chapters, progress
  /// and bookmarks. Idempotent.
  ///
  /// The title's local cover file is deleted afterwards when no other title
  /// references it. File deletion is best effort: a missing or locked file never
  /// makes the database write fail.
  Future<void> remove(String mangaId);
}
