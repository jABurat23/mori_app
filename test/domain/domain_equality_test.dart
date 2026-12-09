import 'package:flutter_test/flutter_test.dart';
import 'package:mori/domain/commands/library_addition.dart';
import 'package:mori/domain/commands/source_link_addition.dart';
import 'package:mori/domain/entities/chapter.dart';
import 'package:mori/domain/entities/chapter_progress.dart';
import 'package:mori/domain/entities/library_entry.dart';
import 'package:mori/domain/entities/manga.dart';
import 'package:mori/domain/entities/manga_source.dart';
import 'package:mori/domain/entities/reader_page.dart';
import 'package:mori/domain/entities/source.dart';
import 'package:mori/domain/enums/library_status.dart';
import 'package:mori/domain/enums/manga_status.dart';
import 'package:mori/domain/enums/source_kind.dart';
import 'package:mori/domain/read_models/duplicate_group.dart';
import 'package:mori/domain/read_models/library_item.dart';
import 'package:mori/domain/read_models/sync_result.dart';
import 'package:mori/domain/value_objects/reading_progress.dart';

final _stamp = DateTime.utc(2026, 12, 9, 10);

Manga _manga({
  String title = 'Solo Leveling',
  List<String> altTitles = const <String>['Na Honjaman Level Up'],
  List<String> genres = const <String>['Action', 'Fantasy'],
}) => Manga(
  id: 'manga-1',
  title: title,
  altTitles: altTitles,
  description: 'A description',
  author: 'Chugong',
  artist: 'Dubu',
  genres: genres,
  status: MangaStatus.ongoing,
  year: 2018,
  coverPath: '/covers/solo.webp',
  coverUrl: 'https://example.test/cover.webp',
  coverColor: 0xFF112233,
  createdAt: _stamp,
  updatedAt: _stamp,
);

Chapter _chapter({String title = 'Chapter 1'}) => Chapter(
  id: 'chapter-1',
  mangaSourceId: 'link-1',
  sourceChapterKey: 'c1',
  number: 1,
  numberDisplay: '1',
  title: title,
  volume: '1',
  lang: 'en',
  pageCount: 20,
  publishedAt: _stamp,
  fetchedAt: _stamp,
);

ChapterDraft _draft({String numberDisplay = '1'}) => ChapterDraft(
  sourceChapterKey: 'c1',
  numberDisplay: numberDisplay,
  number: 1,
  title: 'Chapter 1',
  volume: '1',
  lang: 'en',
  pageCount: 20,
  publishedAt: _stamp,
);

ChapterProgress _progress({bool isRead = true}) => ChapterProgress(
  chapterId: 'chapter-1',
  isRead: isRead,
  progress: ReadingProgress(pageIndex: 2, fraction: 0.5),
  updatedAt: _stamp,
);

LibraryEntry _entry({String? notes = 'read on the train'}) => LibraryEntry(
  mangaId: 'manga-1',
  status: LibraryStatus.reading,
  isFavorite: true,
  sortOrder: 3,
  notes: notes,
  addedAt: _stamp,
  lastReadAt: _stamp,
);

MangaSource _mangaSource({int chapterCount = 10}) => MangaSource(
  id: 'link-1',
  mangaId: 'manga-1',
  sourceId: 'mangadex',
  sourceMangaKey: 'abc-123',
  sourceUrl: 'https://example.test/solo',
  sourceTitle: 'Solo Leveling (source)',
  latestChapterNumber: 7,
  chapterCount: chapterCount,
  lastSyncedAt: _stamp,
);

ReaderPage _page({String url = 'https://example.test/1.png'}) => ReaderPage(
  chapterId: 'chapter-1',
  pageIndex: 0,
  url: url,
  headers: const <String, String>{'Referer': 'https://example.test'},
  width: 800,
  height: 1200,
  byteSize: 4096,
  fetchedAt: _stamp,
);

Source _source({String displayName = 'Local Files'}) => Source(
  id: 'local',
  displayName: displayName,
  version: '1.0.0',
  kind: SourceKind.local,
  config: const <String, Object?>{'root': r'C:\Manga'},
  installedAt: _stamp,
  updatedAt: _stamp,
);

DuplicateGroup _group({bool authorsDiffer = false}) =>
    DuplicateGroup(items: <Manga>[_manga()], authorsDiffer: authorsDiffer);

LibraryItem _item() => LibraryItem(manga: _manga(), entry: _entry());

SyncResult _sync({int inserted = 1}) =>
    SyncResult(inserted: inserted, updated: 2, unchanged: 3);

LibraryAddition _addition({
  String title = 'Solo Leveling',
  List<String> genres = const <String>['Action'],
}) => LibraryAddition(
  title: title,
  sourceId: 'local',
  sourceMangaKey: 'solo-leveling',
  altTitles: const <String>['Na Honjaman Level Up'],
  description: 'A description',
  author: 'Chugong',
  artist: 'Dubu',
  genres: genres,
  mangaStatus: MangaStatus.ongoing,
  year: 2018,
  coverPath: '/covers/solo.webp',
  coverUrl: 'https://example.test/cover.webp',
  coverColor: 0xFF112233,
  sourceUrl: 'https://example.test/solo',
  sourceTitle: 'Solo Leveling (source)',
  chapters: <ChapterDraft>[_draft()],
  libraryStatus: LibraryStatus.reading,
  isFavorite: true,
  notes: 'read on the train',
);

SourceLinkAddition _link({String? sourceUrl = 'https://example.test/solo'}) =>
    SourceLinkAddition(
      mangaId: 'manga-1',
      sourceId: 'mangadex',
      sourceMangaKey: 'abc-123',
      sourceUrl: sourceUrl,
      sourceTitle: 'Solo Leveling (source)',
      chapters: <ChapterDraft>[_draft()],
    );

void main() {
  group('value equality and copyWith', () {
    test('Manga', () {
      final a = _manga();
      final b = _manga();

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);

      final changed = a.copyWith(title: 'Solo Leveling: Ragnarok');
      expect(changed.title, 'Solo Leveling: Ragnarok');
      expect(changed, isNot(equals(a)));
      expect(changed.copyWith(title: a.title), equals(a));
    });

    test('Manga list fields compare by value', () {
      expect(
        _manga(altTitles: <String>['A']),
        equals(_manga(altTitles: <String>['A'])),
      );
      expect(
        _manga(altTitles: <String>['A']).hashCode,
        _manga(altTitles: <String>['A']).hashCode,
      );
      expect(
        _manga(altTitles: <String>['A']),
        isNot(equals(_manga(altTitles: <String>['B']))),
      );
      expect(
        _manga(genres: <String>['Action']),
        equals(_manga(genres: <String>['Action'])),
      );
      expect(
        _manga(genres: <String>['Action']),
        isNot(equals(_manga(genres: <String>['Drama']))),
      );
    });

    test('Chapter', () {
      final a = _chapter();
      final b = _chapter();

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);

      final changed = a.copyWith(title: 'Chapter 2');
      expect(changed.title, 'Chapter 2');
      expect(changed, isNot(equals(a)));
      expect(changed.copyWith(title: a.title), equals(a));
    });

    test('ChapterDraft', () {
      final a = _draft();
      final b = _draft();

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);

      final changed = a.copyWith(numberDisplay: '1.5');
      expect(changed.numberDisplay, '1.5');
      expect(changed, isNot(equals(a)));
      expect(changed.copyWith(numberDisplay: a.numberDisplay), equals(a));
    });

    test('ChapterProgress', () {
      final a = _progress();
      final b = _progress();

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);

      final changed = a.copyWith(isRead: false);
      expect(changed.isRead, isFalse);
      expect(changed, isNot(equals(a)));
      expect(changed.copyWith(isRead: a.isRead), equals(a));
    });

    test('LibraryEntry', () {
      final a = _entry();
      final b = _entry();

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);

      final changed = a.copyWith(notes: 'finished');
      expect(changed.notes, 'finished');
      expect(changed, isNot(equals(a)));
      expect(changed.copyWith(notes: a.notes), equals(a));
    });

    test('MangaSource', () {
      final a = _mangaSource();
      final b = _mangaSource();

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);

      final changed = a.copyWith(chapterCount: 11);
      expect(changed.chapterCount, 11);
      expect(changed, isNot(equals(a)));
      expect(changed.copyWith(chapterCount: a.chapterCount), equals(a));
    });

    test('ReaderPage', () {
      final a = _page();
      final b = _page();

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);

      final changed = a.copyWith(url: 'https://example.test/2.png');
      expect(changed.url, 'https://example.test/2.png');
      expect(changed, isNot(equals(a)));
      expect(changed.copyWith(url: a.url), equals(a));
    });

    test('ReaderPage header maps compare by value', () {
      expect(
        _page().copyWith(headers: const <String, String>{'Referer': 'x'}),
        equals(
          _page().copyWith(headers: const <String, String>{'Referer': 'x'}),
        ),
      );
      expect(
        _page().copyWith(headers: const <String, String>{'Referer': 'x'}),
        isNot(
          equals(
            _page().copyWith(headers: const <String, String>{'Referer': 'y'}),
          ),
        ),
      );
    });

    test('Source', () {
      final a = _source();
      final b = _source();

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);

      final changed = a.copyWith(displayName: 'MangaDex');
      expect(changed.displayName, 'MangaDex');
      expect(changed, isNot(equals(a)));
      expect(changed.copyWith(displayName: a.displayName), equals(a));
    });

    test('Source config maps compare by value', () {
      expect(
        _source().copyWith(
          config: const <String, Object?>{'root': r'C:\Manga'},
        ),
        equals(
          _source().copyWith(
            config: const <String, Object?>{'root': r'C:\Manga'},
          ),
        ),
      );
      expect(
        _source().copyWith(
          config: const <String, Object?>{'root': r'C:\Manga'},
        ),
        isNot(
          equals(
            _source().copyWith(
              config: const <String, Object?>{'root': r'D:\Manga'},
            ),
          ),
        ),
      );
    });

    test('DuplicateGroup', () {
      final a = _group();
      final b = _group();

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);

      final changed = a.copyWith(authorsDiffer: true);
      expect(changed.authorsDiffer, isTrue);
      expect(changed, isNot(equals(a)));
      expect(changed.copyWith(authorsDiffer: a.authorsDiffer), equals(a));
    });

    test('DuplicateGroup item lists compare by value', () {
      expect(
        _group().copyWith(items: <Manga>[_manga(title: 'A')]),
        equals(_group().copyWith(items: <Manga>[_manga(title: 'A')])),
      );
      expect(
        _group().copyWith(items: <Manga>[_manga(title: 'A')]),
        isNot(equals(_group().copyWith(items: <Manga>[_manga(title: 'B')]))),
      );
    });

    test('LibraryItem', () {
      final a = _item();
      final b = _item();

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);

      final changed = a.copyWith(manga: _manga(title: 'Other'));
      expect(changed.manga.title, 'Other');
      expect(changed, isNot(equals(a)));
      expect(changed.copyWith(manga: a.manga), equals(a));
    });

    test('SyncResult', () {
      final a = _sync();
      final b = _sync();

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
      expect(a.total, 6);

      final changed = a.copyWith(inserted: 9);
      expect(changed.inserted, 9);
      expect(changed, isNot(equals(a)));
      expect(changed.copyWith(inserted: a.inserted), equals(a));
      expect(SyncResult.empty(), equals(const SyncResult()));
    });

    test('LibraryAddition', () {
      final a = _addition();
      final b = _addition();

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);

      final changed = a.copyWith(title: 'Other');
      expect(changed.title, 'Other');
      expect(changed, isNot(equals(a)));
      expect(changed.copyWith(title: a.title), equals(a));
    });

    test('LibraryAddition list fields compare by value', () {
      expect(
        _addition(genres: <String>['Action']),
        equals(_addition(genres: <String>['Action'])),
      );
      expect(
        _addition(genres: <String>['Action']),
        isNot(equals(_addition(genres: <String>['Drama']))),
      );
      expect(
        _addition().copyWith(altTitles: const <String>['A']),
        equals(_addition().copyWith(altTitles: const <String>['A'])),
      );
      expect(
        _addition().copyWith(chapters: <ChapterDraft>[_draft()]),
        equals(_addition().copyWith(chapters: <ChapterDraft>[_draft()])),
      );
    });

    test('SourceLinkAddition', () {
      final a = _link();
      final b = _link();

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);

      final changed = a.copyWith(sourceUrl: 'https://example.test/other');
      expect(changed.sourceUrl, 'https://example.test/other');
      expect(changed, isNot(equals(a)));
      expect(changed.copyWith(sourceUrl: a.sourceUrl), equals(a));
    });

    test('SourceLinkAddition chapter lists compare by value', () {
      expect(
        _link().copyWith(chapters: <ChapterDraft>[_draft()]),
        equals(_link().copyWith(chapters: <ChapterDraft>[_draft()])),
      );
      expect(
        _link().copyWith(chapters: <ChapterDraft>[_draft()]),
        isNot(
          equals(
            _link().copyWith(
              chapters: <ChapterDraft>[_draft(numberDisplay: '2')],
            ),
          ),
        ),
      );
    });
  });
}
