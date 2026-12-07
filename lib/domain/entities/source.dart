import '../enums/source_kind.dart';

/// An installed source adapter.
///
/// [enabled] only hides the source from Browse; it never deletes anything
/// (`docs/DATABASE.md` A3.2). Removing a source that still has library titles
/// is rejected by the repository, matching invariant #2 in `AGENTS.md`.
final class Source {
  const Source({
    required this.id,
    required this.displayName,
    required this.version,
    required this.kind,
    this.lang = 'all',
    this.enabled = true,
    this.config = const <String, Object?>{},
    required this.installedAt,
    required this.updatedAt,
  });

  /// Adapter-defined stable id: `local`, `mangadex`, `js:example.org`.
  final String id;

  final String displayName;
  final String version;
  final SourceKind kind;
  final String lang;
  final bool enabled;

  /// Adapter-owned JSON, kept as a decoded map in the domain.
  final Map<String, Object?> config;

  final DateTime installedAt;
  final DateTime updatedAt;
}
