import 'package:freezed_annotation/freezed_annotation.dart';

import '../entities/manga.dart';

part 'duplicate_group.freezed.dart';

/// Two or more titles that normalise to the same title.
///
/// Grouping is deliberately title-only: sources disagree wildly about authors,
/// artists and romanisation, and requiring an author match would hide the
/// duplicates users complain about most. [authorsDiffer] carries the warning
/// instead, so the merge UI can ask before combining titles whose names match
/// but whose credited authors do not.
@freezed
abstract class DuplicateGroup with _$DuplicateGroup {
  const factory DuplicateGroup({
    /// Titles in the group, oldest first. Always at least two.
    required List<Manga> items,

    /// Whether the group's non-empty author credits are not all the same.
    ///
    /// A title with no credited author and a title with one counts as differing:
    /// the user should see the warning rather than silently lose the credit.
    required bool authorsDiffer,
  }) = _DuplicateGroup;
}
