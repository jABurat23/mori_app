import 'package:flutter_test/flutter_test.dart';
import 'package:mori/core/database/app_database.dart';
import 'package:mori/data/repositories/drift_settings_repository.dart';
import 'package:mori/domain/repositories/settings_repository.dart';

import '../../support/repository_support.dart';

void main() {
  late AppDatabase db;
  late FixedClock clock;
  late DriftSettingsRepository settings;

  setUp(() {
    db = createTestDatabase();
    clock = FixedClock(DateTime.utc(2026, 12, 7, 9, 30));
    settings = DriftSettingsRepository(db, clock: clock);
  });

  tearDown(() async {
    await db.close();
  });

  test('get returns null for an unset key', () async {
    expect(await settings.get('local.rootPath'), isNull);
  });

  test('set then get round-trips the value', () async {
    await settings.set(settingsKeyLocalRoot, r'C:\Manga');
    expect(await settings.get(settingsKeyLocalRoot), r'C:\Manga');
  });

  test('set overwrites an existing value', () async {
    await settings.set(settingsKeyLocalRoot, r'C:\Old');
    await settings.set(settingsKeyLocalRoot, r'C:\New');
    expect(await settings.get(settingsKeyLocalRoot), r'C:\New');
  });

  test('remove deletes the value and unset removes are no-ops', () async {
    await settings.set(settingsKeyLocalRoot, r'C:\Manga');
    await settings.remove(settingsKeyLocalRoot);
    expect(await settings.get(settingsKeyLocalRoot), isNull);

    await settings.remove(settingsKeyLocalRoot);
    expect(await settings.get(settingsKeyLocalRoot), isNull);
  });

  test('watch emits the current value and every change', () async {
    final emissions = <String?>[];
    final subscription = settings
        .watch(settingsKeyLocalRoot)
        .listen(emissions.add);

    await Future<void>.delayed(Duration.zero);
    await settings.set(settingsKeyLocalRoot, r'C:\Manga');
    await settings.set(settingsKeyLocalRoot, r'C:\Other');
    await settings.remove(settingsKeyLocalRoot);
    await Future<void>.delayed(Duration.zero);
    await subscription.cancel();

    expect(emissions, <String?>[null, r'C:\Manga', r'C:\Other', null]);
  });

  test('updated_at is stamped from the injected clock', () async {
    await settings.set(settingsKeyLocalRoot, r'C:\Manga');
    var row = await (db.select(
      db.settings,
    )..where((t) => t.key.equals(settingsKeyLocalRoot))).getSingle();
    expect(
      row.updatedAt,
      DateTime.utc(2026, 12, 7, 9, 30).millisecondsSinceEpoch,
    );

    clock.advance(const Duration(hours: 2));
    await settings.set(settingsKeyLocalRoot, r'C:\Other');
    row = await (db.select(
      db.settings,
    )..where((t) => t.key.equals(settingsKeyLocalRoot))).getSingle();
    expect(
      row.updatedAt,
      DateTime.utc(2026, 12, 7, 11, 30).millisecondsSinceEpoch,
    );
  });
}
