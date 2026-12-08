import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/entities/source.dart';
import '../../domain/enums/source_kind.dart';
import 'date_time_mapper.dart';

extension SourceRowMapper on SourceData {
  Source toEntity() => Source(
    id: id,
    displayName: displayName,
    version: version,
    kind: SourceKind.parse(kind),
    lang: lang,
    enabled: enabled,
    config: _decodeConfig(config),
    installedAt: dateTimeFromEpochMillis(installedAt),
    updatedAt: dateTimeFromEpochMillis(updatedAt),
  );
}

extension SourceEntityMapper on Source {
  SourcesCompanion toCompanion() => SourcesCompanion(
    id: Value(id),
    displayName: Value(displayName),
    version: Value(version),
    kind: Value(kind.storageValue),
    lang: Value(lang),
    enabled: Value(enabled),
    config: Value(jsonEncode(config)),
    installedAt: Value(epochMillisFromDateTime(installedAt)),
    updatedAt: Value(epochMillisFromDateTime(updatedAt)),
  );

  /// The columns an install/update may rewrite.
  ///
  /// `enabled` and `installedAt` are deliberately absent: an adapter update must
  /// not switch a disabled source back on or pretend it was just installed.
  SourcesCompanion toMetadataCompanion() => SourcesCompanion(
    displayName: Value(displayName),
    version: Value(version),
    kind: Value(kind.storageValue),
    lang: Value(lang),
    config: Value(jsonEncode(config)),
    updatedAt: Value(epochMillisFromDateTime(updatedAt)),
  );
}

Map<String, Object?> _decodeConfig(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is! Map<String, dynamic>) {
    return const <String, Object?>{};
  }
  return <String, Object?>{
    for (final entry in decoded.entries) entry.key: entry.value as Object?,
  };
}
