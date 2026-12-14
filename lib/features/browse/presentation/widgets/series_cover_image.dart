import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/mori_colors.dart';
import '../../../../data/local/series_cover_loader.dart';
import '../../../../data/sources/local/local_scan_result.dart';

/// The cover of one Browse series, decoded off the UI isolate.
///
/// The bytes come from [SeriesCoverLoader], which reads them lazily on the
/// first build of this widget and serves later builds from its LRU. A series
/// with no readable cover (no loose image, no pages, a corrupt archive) falls
/// back to the tinted initial — never an error, because a missing cover is not
/// a failed scan.
class SeriesCoverImage extends StatelessWidget {
  const SeriesCoverImage({
    super.key,
    required this.series,
    required this.loader,
    this.initialFontSize = 40,
  });

  final LocalSeriesScan series;
  final SeriesCoverLoader loader;

  /// Size of the fallback initial; the grid uses 40, the sheet 26.
  final double initialFontSize;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      // Called from build on purpose: the loader returns the cached future for
      // a series that has been built before and reads the disk only once.
      future: loader.load(series),
      builder: (context, snapshot) {
        final bytes = snapshot.data;
        if (bytes == null) {
          return _CoverInitial(
            title: series.details.title,
            fontSize: initialFontSize,
          );
        }
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          cacheWidth: SeriesCoverLoader.decodeWidth,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => _CoverInitial(
            title: series.details.title,
            fontSize: initialFontSize,
          ),
        );
      },
    );
  }
}

class _CoverInitial extends StatelessWidget {
  const _CoverInitial({required this.title, required this.fontSize});

  final String title;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;
    return ColoredBox(
      color: colors.surfaceSunken,
      child: Center(
        child: Text(
          _initial(title),
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w600,
            height: 1,
            color: colors.onSurface.withValues(alpha: 0.18),
          ),
        ),
      ),
    );
  }

  /// The first non-blank character, upper-cased — a stable, cheap placeholder
  /// that is legible at 40px and still identifies the series at 26px.
  static String _initial(String title) {
    for (final codeUnit in title.codeUnits) {
      final character = String.fromCharCode(codeUnit);
      if (character.trim().isNotEmpty) {
        return character.toUpperCase();
      }
    }
    return '?';
  }
}
