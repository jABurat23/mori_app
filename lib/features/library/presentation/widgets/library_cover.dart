import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/mori_colors.dart';
import '../../../../app/theme/mori_shape.dart';
import '../../../../app/theme/radii.dart';
import '../../../../app/theme/typography.dart';

/// A cover: the image at [coverPath] when it exists and decodes, otherwise a
/// flat tint with the title's first letter.
///
/// Corners are continuous (Visual language v2): the image is clipped by the
/// [MoriShape] superellipse at the cover radius token, not a circular arc.
/// The fallback is deterministic, so a missing file never flashes a loading
/// spinner and a card never collapses. [coverColor] is the source's own colour
/// (0xFFAARRGGBB); `null` uses the neutral surface token.
class LibraryCover extends StatelessWidget {
  const LibraryCover({
    super.key,
    required this.title,
    this.coverPath,
    this.coverColor,
    this.width,
    this.height,
    this.radius = MoriRadii.cover,
  });

  final String title;
  final String? coverPath;
  final int? coverColor;
  final double? width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final fallback = _CoverFallback(
      title: title,
      color: coverColor,
      radius: radius,
      letterSize: height == null ? 40 : height! * 0.38,
    );

    final Widget image;
    final path = coverPath;
    if (path == null) {
      image = fallback;
    } else {
      image = ClipPath(
        clipper: ShapeBorderClipper(shape: MoriShape.r(radius)),
        child: Image.file(
          File(path),
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => fallback,
        ),
      );
    }

    if (width != null || height != null) {
      return SizedBox(width: width, height: height, child: image);
    }
    return image;
  }
}

class _CoverFallback extends StatelessWidget {
  const _CoverFallback({
    required this.title,
    required this.color,
    required this.radius,
    required this.letterSize,
  });

  final String title;
  final int? color;
  final double radius;
  final double letterSize;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).mori;
    final background = color == null ? colors.surfaceSunken : Color(color!);
    return DecoratedBox(
      decoration: MoriShape.decoration(color: background, radius: radius),
      child: Center(
        child: Text(
          _initial(title),
          style: TextStyle(
            fontFamily: MoriType.sansFamily,
            fontFamilyFallback: MoriType.sansFallback,
            fontSize: letterSize,
            fontWeight: FontWeight.w600,
            height: 1,
            color: colors.onSurface.withValues(alpha: 0.18),
          ),
        ),
      ),
    );
  }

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
