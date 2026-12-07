import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

final _importPattern = RegExp(
  r'''^import\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

void main() {
  test('the domain layer imports nothing outward', () {
    final files = Directory('lib/domain')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .toList();

    expect(files, isNotEmpty, reason: 'domain layer should have sources');

    final violations = <String>[];
    for (final file in files) {
      final source = file.readAsStringSync();
      for (final match in _importPattern.allMatches(source)) {
        final uri = match.group(1)!;
        if (uri.startsWith('dart:')) {
          continue;
        }
        if (uri.startsWith('package:mori/')) {
          final target = p.join('lib', uri.substring('package:mori/'.length));
          if (!p.isWithin('lib/domain', target)) {
            violations.add('${file.path} -> $uri');
          }
          continue;
        }
        if (uri.startsWith('package:')) {
          violations.add('${file.path} -> $uri');
          continue;
        }

        final target = p.normalize(p.join(p.dirname(file.path), uri));
        if (!p.isWithin('lib/domain', target)) {
          violations.add('${file.path} -> $uri');
        }
      }
    }

    expect(
      violations,
      isEmpty,
      reason:
          'lib/domain must stay pure: no Flutter, Drift, Dio, data or features',
    );
  });
}
