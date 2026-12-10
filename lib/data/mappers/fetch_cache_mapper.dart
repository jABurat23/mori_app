import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/entities/cached_response.dart';
import 'date_time_mapper.dart';

extension FetchCacheRowMapper on FetchCacheData {
  /// Builds the domain entry from a row and the body bytes the repository
  /// already loaded (inline text or file contents).
  CachedResponse toEntity({required Uint8List body}) => CachedResponse(
    cacheKey: cacheKey,
    sourceId: sourceId,
    url: url,
    statusCode: statusCode,
    etag: etag,
    lastModified: lastModified,
    contentType: contentType,
    body: body,
    fetchedAt: dateTimeFromEpochMillis(fetchedAt),
    expiresAt: expiresAt == null ? null : dateTimeFromEpochMillis(expiresAt!),
  );
}

extension CachedResponseEntityMapper on CachedResponse {
  /// [bodyInline] and [bodyPath] are mutually exclusive: whichever the
  /// repository chose for this body.
  SourceFetchCacheCompanion toCompanion({
    required String? bodyInline,
    required String? bodyPath,
  }) => SourceFetchCacheCompanion(
    cacheKey: Value(cacheKey),
    sourceId: Value(sourceId),
    url: Value(url),
    statusCode: Value(statusCode),
    etag: Value(etag),
    lastModified: Value(lastModified),
    contentType: Value(contentType),
    bodyInline: Value(bodyInline),
    bodyPath: Value(bodyPath),
    fetchedAt: Value(epochMillisFromDateTime(fetchedAt)),
    expiresAt: Value(
      expiresAt == null ? null : epochMillisFromDateTime(expiresAt!),
    ),
  );
}
