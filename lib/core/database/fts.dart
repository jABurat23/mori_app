/// Full-text search schema (`docs/DATABASE.md` §4).
///
/// `manga_fts` is an ordinary FTS5 table keyed by the UNINDEXED `manga_id`, not an
/// external-content table. An external-content table (`content='manga'`) can silently
/// desync after `VACUUM` because `manga` has a `TEXT` primary key and the external
/// rowid mapping is not stable. Here the triggers own the copy of the searchable text.
///
/// The triggers are deliberately narrow: only `title`, `alt_titles`, `author` and
/// `description` changes reindex, so cover and `updated_at` writes do not.
///
/// Every statement is `IF NOT EXISTS` so a future migration can re-run this whole
/// batch idempotently after rebuilding the `manga` table.
library;

/// Creates the FTS5 index. `alt_titles` is stored as a flattened space-joined string.
const String mangaFtsTable = '''
CREATE VIRTUAL TABLE IF NOT EXISTS manga_fts USING fts5(
  manga_id UNINDEXED,
  title,
  alt_titles,
  author,
  description,
  tokenize = 'unicode61 remove_diacritics 2'
)
''';

/// Keeps `manga_fts` in sync when a title is added.
const String mangaFtsInsertTrigger = '''
CREATE TRIGGER IF NOT EXISTS manga_fts_ai AFTER INSERT ON manga BEGIN
  INSERT INTO manga_fts (manga_id, title, alt_titles, author, description)
  VALUES (
    new.id,
    new.title,
    (SELECT group_concat(value, ' ') FROM json_each(new.alt_titles)),
    new.author,
    new.description
  );
END
''';

/// Reindexes only when searchable metadata changes. `AFTER UPDATE OF` keeps cover,
/// `status`, `year` and timestamp writes from churning the FTS table.
const String mangaFtsUpdateTrigger = '''
CREATE TRIGGER IF NOT EXISTS manga_fts_au
AFTER UPDATE OF title, alt_titles, author, description ON manga BEGIN
  DELETE FROM manga_fts WHERE manga_id = old.id;
  INSERT INTO manga_fts (manga_id, title, alt_titles, author, description)
  VALUES (
    new.id,
    new.title,
    (SELECT group_concat(value, ' ') FROM json_each(new.alt_titles)),
    new.author,
    new.description
  );
END
''';

/// Removes the search row when a title is deleted.
const String mangaFtsDeleteTrigger = '''
CREATE TRIGGER IF NOT EXISTS manga_fts_ad AFTER DELETE ON manga BEGIN
  DELETE FROM manga_fts WHERE manga_id = old.id;
END
''';

/// All FTS statements, in creation order. Run after `Migrator.createAll()`.
const List<String> mangaFtsStatements = [
  mangaFtsTable,
  mangaFtsInsertTrigger,
  mangaFtsUpdateTrigger,
  mangaFtsDeleteTrigger,
];
