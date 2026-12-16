import 'package:freezed_annotation/freezed_annotation.dart';

part 'duplicate_hint.freezed.dart';

/// A library title that would duplicate a series being added from Browse.
///
/// Produced by `LocalLibraryService.findPossibleDuplicates` with no side
/// effects: it is advice for the add sheet, never a merge. MORI has no merge
/// screen yet, so the copy that shows this hint must say that adding creates a
/// separate entry rather than promise an automatic merge.
@freezed
abstract class DuplicateHint with _$DuplicateHint {
  const factory DuplicateHint({
    /// The existing title's MORI id.
    required String mangaId,

    /// The existing title as the library spells it.
    required String title,

    /// Display names of the sources that existing title is linked to, in the
    /// same order as its links (stable by link id).
    @Default(<String>[]) List<String> sourceNames,
  }) = _DuplicateHint;
}
