import 'dart:typed_data';

import 'package:freezed_annotation/freezed_annotation.dart';

part 'cached_response.freezed.dart';

/// A stored HTTP response from a source adapter (`docs/DATABASE.md` §3.11).
///
/// The cache key is supplied by the caller: this layer never hashes anything,
/// so the key format is defined once the source layer exists. Small, valid
/// UTF-8 bodies are stored inline; everything else lives in a file under
/// `<data root>/cache/http` and is read back through the repository.
@freezed
abstract class CachedResponse with _$CachedResponse {
  const CachedResponse._();

  const factory CachedResponse({
    required String cacheKey,
    required String sourceId,
    required String url,
    required int statusCode,
    String? etag,
    String? lastModified,
    String? contentType,

    /// Raw response bytes; the repository chooses inline or file storage.
    required Uint8List body,
    required DateTime fetchedAt,
    DateTime? expiresAt,
  }) = _CachedResponse;

  /// Whether [now] is past [expiresAt].
  ///
  /// The boundary is strictly later: a row that expires exactly at [now] is
  /// still valid, matching the sweep's `expires_at < now` rule.
  bool isExpired(DateTime now) {
    final expires = expiresAt;
    return expires != null && expires.isBefore(now);
  }
}
