import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

final _importPattern = RegExp(
  r'''^import\s+['"]([^'"]+)['"]''',
  multiLine: true,
);

/// The only external package the domain layer may import.
const allowedDomainPackageImport =
    'package:freezed_annotation/freezed_annotation.dart';

/// Returns one `path -> uri` entry for every outward import under [root].
///
/// A file may import `dart:` libraries (except `dart:ui`), `package:mori/`
/// paths that stay inside the root, relative paths that stay inside the root,
/// and exactly [allowedDomainPackageImport]. `part` directives are not imports
/// and are ignored.
List<String> findDomainViolations(Directory root) {
  final rootPath = p.normalize(root.absolute.path);
  final files = root
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.dart'))
      .toList();

  final violations = <String>[];
  for (final file in files) {
    final source = file.readAsStringSync();
    for (final match in _importPattern.allMatches(source)) {
      final uri = match.group(1)!;
      if (uri.startsWith('dart:')) {
        if (uri == 'dart:ui') {
          violations.add('${file.path} -> $uri');
        }
        continue;
      }
      if (uri.startsWith('package:mori/')) {
        final target = p.join(rootPath, uri.substring('package:mori/'.length));
        if (!p.isWithin(rootPath, p.normalize(target))) {
          violations.add('${file.path} -> $uri');
        }
        continue;
      }
      if (uri.startsWith('package:')) {
        if (uri != allowedDomainPackageImport) {
          violations.add('${file.path} -> $uri');
        }
        continue;
      }

      final target = p.normalize(p.join(p.dirname(file.path), uri));
      if (!p.isWithin(rootPath, target)) {
        violations.add('${file.path} -> $uri');
      }
    }
  }
  return violations;
}

Directory _tempRoot() => Directory.systemTemp.createTempSync('mori_domain_');

void _write(Directory root, String relativePath, String contents) {
  final file = File(p.join(root.path, relativePath));
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(contents);
}

void main() {
  group('findDomainViolations', () {
    late Directory root;

    setUp(() {
      root = _tempRoot();
    });

    tearDown(() {
      root.deleteSync(recursive: true);
    });

    test('the real domain layer has no violations', () {
      final domain = Directory(p.join('lib', 'domain'));
      expect(domain.existsSync(), isTrue);

      final violations = findDomainViolations(domain);

      expect(
        violations,
        isEmpty,
        reason:
            'lib/domain must stay pure: only $allowedDomainPackageImport, '
            'dart: (except dart:ui), package:mori/ inside lib/domain and '
            'relative imports inside lib/domain are allowed',
      );
    });

    test('accepts the Freezed annotation and dart:core', () {
      _write(root, 'entity.dart', '''
import 'dart:core';

import 'package:freezed_annotation/freezed_annotation.dart';

part 'entity.freezed.dart';
''');

      expect(findDomainViolations(root), isEmpty);
    });

    test('rejects package:drift/drift.dart', () {
      _write(root, 'entity.dart', '''
import 'package:drift/drift.dart';
''');

      final violations = findDomainViolations(root);

      expect(violations, hasLength(1));
      expect(violations.single, contains('package:drift/drift.dart'));
    });

    test('rejects a different freezed_annotation URI', () {
      _write(root, 'entity.dart', '''
import 'package:freezed_annotation/other.dart';
''');

      final violations = findDomainViolations(root);

      expect(violations, hasLength(1));
      expect(
        violations.single,
        contains('package:freezed_annotation/other.dart'),
      );
    });

    test('rejects a relative import that leaves the domain root', () {
      _write(root, 'manga.dart', '''
import '../data/manga_row.dart';
''');

      final violations = findDomainViolations(root);

      expect(violations, hasLength(1));
      expect(violations.single, contains('../data/manga_row.dart'));
    });

    test('part directives are not treated as imports', () {
      _write(root, 'entity.dart', '''
import 'package:freezed_annotation/freezed_annotation.dart';

part 'entity.freezed.dart';
part 'entity.g.dart';
''');

      expect(findDomainViolations(root), isEmpty);
    });

    test('rejects dart:ui', () {
      _write(root, 'entity.dart', '''
import 'dart:ui';
''');

      final violations = findDomainViolations(root);

      expect(violations, hasLength(1));
      expect(violations.single, contains('dart:ui'));
    });
  });
}
