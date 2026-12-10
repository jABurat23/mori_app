import 'package:flutter_test/flutter_test.dart';
import 'package:mori/domain/entities/reader_page.dart';
import 'package:mori/domain/enums/source_kind.dart';
import 'package:mori/domain/value_objects/page_cache_status.dart';

ReaderPage _page({int pageIndex = 0, DateTime? fetchedAt}) => ReaderPage(
  chapterId: 'chapter-1',
  pageIndex: pageIndex,
  url: 'https://example.test/$pageIndex.jpg',
  fetchedAt: fetchedAt,
);

void main() {
  final now = DateTime.utc(2026, 12, 10, 12);
  const ttl = Duration(minutes: 15);

  test('no pages is missing', () {
    expect(
      pageCacheStatus(
        pages: const <ReaderPage>[],
        chapterFetchedAt: now,
        sourceKind: SourceKind.builtin,
        ttl: ttl,
        now: now,
      ),
      PageCacheStatus.missing,
    );
  });

  test('a known page count that disagrees is stale', () {
    expect(
      pageCacheStatus(
        pages: <ReaderPage>[_page(fetchedAt: now)],
        chapterFetchedAt: now,
        chapterPageCount: 2,
        sourceKind: SourceKind.builtin,
        ttl: ttl,
        now: now,
      ),
      PageCacheStatus.stale,
    );
  });

  test('a matching page count does not by itself go stale', () {
    expect(
      pageCacheStatus(
        pages: <ReaderPage>[
          _page(fetchedAt: now),
          _page(pageIndex: 1, fetchedAt: now),
        ],
        chapterFetchedAt: now.subtract(const Duration(days: 1)),
        chapterPageCount: 2,
        sourceKind: SourceKind.builtin,
        ttl: ttl,
        now: now,
      ),
      PageCacheStatus.fresh,
    );
  });

  test('a chapter newer than its oldest page is stale', () {
    expect(
      pageCacheStatus(
        pages: <ReaderPage>[
          _page(fetchedAt: now.subtract(const Duration(minutes: 1))),
        ],
        chapterFetchedAt: now,
        sourceKind: SourceKind.builtin,
        ttl: ttl,
        now: now,
      ),
      PageCacheStatus.stale,
    );
  });

  test('the oldest page decides the age', () {
    expect(
      pageCacheStatus(
        pages: <ReaderPage>[
          _page(fetchedAt: now.subtract(const Duration(hours: 2))),
          _page(pageIndex: 1, fetchedAt: now),
        ],
        chapterFetchedAt: now.subtract(const Duration(hours: 3)),
        sourceKind: SourceKind.builtin,
        ttl: ttl,
        now: now,
      ),
      PageCacheStatus.stale,
    );
  });

  test('exactly at the ttl is stale', () {
    expect(
      pageCacheStatus(
        pages: <ReaderPage>[_page(fetchedAt: now.subtract(ttl))],
        chapterFetchedAt: now.subtract(ttl),
        sourceKind: SourceKind.builtin,
        ttl: ttl,
        now: now,
      ),
      PageCacheStatus.stale,
    );
  });

  test('just under the ttl is fresh', () {
    expect(
      pageCacheStatus(
        pages: <ReaderPage>[
          _page(fetchedAt: now.subtract(ttl - const Duration(seconds: 1))),
        ],
        chapterFetchedAt: now.subtract(ttl),
        sourceKind: SourceKind.builtin,
        ttl: ttl,
        now: now,
      ),
      PageCacheStatus.fresh,
    );
  });

  test('local pages never age out', () {
    expect(
      pageCacheStatus(
        pages: <ReaderPage>[
          _page(fetchedAt: now.subtract(const Duration(days: 30))),
        ],
        chapterFetchedAt: now.subtract(const Duration(days: 30)),
        sourceKind: SourceKind.local,
        ttl: ttl,
        now: now,
      ),
      PageCacheStatus.fresh,
    );
  });

  test('local pages still go stale on a page count mismatch', () {
    expect(
      pageCacheStatus(
        pages: <ReaderPage>[
          _page(fetchedAt: now.subtract(const Duration(days: 30))),
        ],
        chapterFetchedAt: now.subtract(const Duration(days: 30)),
        chapterPageCount: 5,
        sourceKind: SourceKind.local,
        ttl: ttl,
        now: now,
      ),
      PageCacheStatus.stale,
    );
  });

  test('local pages still go stale when the chapter is newer', () {
    expect(
      pageCacheStatus(
        pages: <ReaderPage>[
          _page(fetchedAt: now.subtract(const Duration(days: 30))),
        ],
        chapterFetchedAt: now.subtract(const Duration(days: 1)),
        sourceKind: SourceKind.local,
        ttl: ttl,
        now: now,
      ),
      PageCacheStatus.stale,
    );
  });

  test('pages without a fetched_at are ignored for age', () {
    expect(
      pageCacheStatus(
        pages: <ReaderPage>[
          _page(),
          _page(
            pageIndex: 1,
            fetchedAt: now.subtract(const Duration(hours: 1)),
          ),
        ],
        chapterFetchedAt: now.subtract(const Duration(hours: 2)),
        sourceKind: SourceKind.builtin,
        ttl: ttl,
        now: now,
      ),
      PageCacheStatus.stale,
    );

    expect(
      pageCacheStatus(
        pages: <ReaderPage>[_page()],
        chapterFetchedAt: now.subtract(const Duration(days: 1)),
        sourceKind: SourceKind.builtin,
        ttl: ttl,
        now: now,
      ),
      PageCacheStatus.fresh,
    );
  });
}
