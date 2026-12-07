import 'dart:convert';

import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/entities/reader_page.dart';
import 'date_time_mapper.dart';

extension ReaderPageRowMapper on PageData {
  ReaderPage toEntity() => ReaderPage(
    chapterId: chapterId,
    pageIndex: pageIndex,
    url: url,
    headers: _decodeHeaders(headers),
    width: width,
    height: height,
    byteSize: byteSize,
    fetchedAt: fetchedAt == null ? null : dateTimeFromEpochMillis(fetchedAt!),
  );
}

extension ReaderPageEntityMapper on ReaderPage {
  PagesCompanion toCompanion() => PagesCompanion(
    chapterId: Value(chapterId),
    pageIndex: Value(pageIndex),
    url: Value(url),
    headers: Value(jsonEncode(headers)),
    width: Value(width),
    height: Value(height),
    byteSize: Value(byteSize),
    fetchedAt: Value(
      fetchedAt == null ? null : epochMillisFromDateTime(fetchedAt!),
    ),
  );
}

Map<String, String> _decodeHeaders(String raw) {
  final decoded = jsonDecode(raw);
  if (decoded is! Map<String, dynamic>) {
    return const <String, String>{};
  }
  final headers = <String, String>{};
  for (final entry in decoded.entries) {
    final value = entry.value;
    if (value is String) {
      headers[entry.key] = value;
    }
  }
  return headers;
}
