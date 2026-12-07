import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/entities/manga.dart';
import '../../domain/enums/manga_status.dart';
import 'date_time_mapper.dart';

extension MangaRowMapper on MangaData {
  Manga toEntity() => Manga(
    id: id,
    title: title,
    altTitles: _decodeStringList(altTitles),
    description: description,
    author: author,
    artist: artist,
    genres: _decodeStringList(genres),
    status: MangaStatus.parse(status),
    year: year,
    coverPath: coverPath,
    coverUrl: coverUrl,
    coverColor: coverColor,
    createdAt: dateTimeFromEpochMillis(createdAt),
    updatedAt: dateTimeFromEpochMillis(updatedAt),
  );
}

extension MangaEntityMapper on Manga {
  MangaCompanion toCompanion() => MangaCompanion(
    id: Value(id),
    title: Value(title),
    altTitles: Value(_encodeStringList(altTitles)),
    description: Value(description),
    author: Value(author),
    artist: Value(artist),
    genres: Value(_encodeStringList(genres)),
    status: Value(status.storageValue),
    year: Value(year),
    coverPath: Value(coverPath),
    coverUrl: Value(coverUrl),
    coverColor: Value(coverColor),
    createdAt: Value(epochMillisFromDateTime(createdAt)),
    updatedAt: Value(epochMillisFromDateTime(updatedAt)),
  );
}

String _encodeStringList(List<String> values) => jsonEncode(values);

List<String> _decodeStringList(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is! List<dynamic>) {
    // The schema only guarantees valid JSON, not a list. Treat an unexpected
    // shape as empty rather than failing the whole library query.
    return const <String>[];
  }
  return <String>[
    for (final value in decoded)
      if (value is String) value,
  ];
}
