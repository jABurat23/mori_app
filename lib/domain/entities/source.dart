import 'package:freezed_annotation/freezed_annotation.dart';

import '../enums/source_kind.dart';

part 'source.freezed.dart';

/// An installed source adapter.
///
/// [enabled] only hides the source from Browse; it never deletes anything
/// (`docs/DATABASE.md` A3.2). Removing a source that still has library titles
/// is rejected by the repository, matching invariant #2 in `AGENTS.md`.
@freezed
abstract class Source with _$Source {
  const factory Source({
    /// Adapter-defined stable id: `local`, `mangadex`, `js:example.org`.
    required String id,
    required String displayName,
    required String version,
    required SourceKind kind,
    @Default('all') String lang,
    @Default(true) bool enabled,

    /// Adapter-owned JSON, kept as a decoded map in the domain.
    @Default(<String, Object?>{}) Map<String, Object?> config,
    required DateTime installedAt,
    required DateTime updatedAt,
  }) = _Source;
}
