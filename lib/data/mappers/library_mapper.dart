import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import '../../domain/entities/library_entry.dart';
import '../../domain/enums/library_status.dart';
import 'date_time_mapper.dart';

extension LibraryEntryRowMapper on LibraryEntryData {
  LibraryEntry toEntity() => LibraryEntry(
    mangaId: mangaId,
    status: LibraryStatus.parse(status),
    isFavorite: isFavorite,
    sortOrder: sortOrder,
    notes: notes,
    addedAt: dateTimeFromEpochMillis(addedAt),
    lastReadAt: lastReadAt == null
        ? null
        : dateTimeFromEpochMillis(lastReadAt!),
  );
}

extension LibraryEntryEntityMapper on LibraryEntry {
  LibraryEntriesCompanion toCompanion() => LibraryEntriesCompanion(
    mangaId: Value(mangaId),
    status: Value(status.storageValue),
    isFavorite: Value(isFavorite),
    sortOrder: Value(sortOrder),
    notes: Value(notes),
    addedAt: Value(epochMillisFromDateTime(addedAt)),
    lastReadAt: Value(
      lastReadAt == null ? null : epochMillisFromDateTime(lastReadAt!),
    ),
  );
}
