import 'package:drift/drift.dart';

/// Cache for source fetch responses (`docs/DATABASE.md` §3.11).
///
/// cache_key = sha256(source_id + method + url + body)
@DataClassName('FetchCacheData')
class SourceFetchCache extends Table {
  TextColumn get cacheKey => text()();

  TextColumn get sourceId => text()();

  TextColumn get url => text()();

  IntColumn get statusCode => integer().withDefault(const Constant(0))();

  TextColumn get etag => text().nullable()();

  TextColumn get lastModified => text().nullable()();

  TextColumn get contentType => text().nullable()();

  /// File under cache/http/ for bodies > 64KB.
  TextColumn get bodyPath => text().nullable()();

  /// Inline for small bodies.
  TextColumn get bodyInline => text().nullable()();

  IntColumn get fetchedAt => integer()();

  IntColumn get expiresAt => integer().nullable()();

  @override
  Set<Column> get primaryKey => {cacheKey};
}
