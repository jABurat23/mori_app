import 'package:flutter_test/flutter_test.dart';
import 'package:mori/domain/value_objects/chapter_name_parser.dart';

void main() {
  group('parseChapterName', () {
    void expectParsed(
      String input, {
      String? seriesName,
      double? number,
      required String numberDisplay,
      String? volume,
      String? title,
    }) {
      final parsed = parseChapterName(input, seriesName: seriesName);
      expect(parsed.number, number, reason: 'number of "$input"');
      expect(
        parsed.numberDisplay,
        numberDisplay,
        reason: 'numberDisplay of "$input"',
      );
      expect(parsed.volume, volume, reason: 'volume of "$input"');
      expect(parsed.title, title, reason: 'title of "$input"');
    }

    test('parses "Chapter 12"', () {
      expectParsed('Chapter 12', number: 12, numberDisplay: '12');
    });

    test('parses "Chapter 12.5 - The Return" with its title', () {
      expectParsed(
        'Chapter 12.5 - The Return',
        number: 12.5,
        numberDisplay: '12.5',
        title: 'The Return',
      );
    });

    test('parses "Ch.005" without leading zeros', () {
      expectParsed('Ch.005', number: 5, numberDisplay: '5');
    });

    test('parses "c012"', () {
      expectParsed('c012', number: 12, numberDisplay: '12');
    });

    test('parses "Vol.03 Ch.012" with volume', () {
      expectParsed(
        'Vol.03 Ch.012',
        number: 12,
        numberDisplay: '12',
        volume: '3',
      );
    });

    test('parses "v03c012" with volume', () {
      expectParsed('v03c012', number: 12, numberDisplay: '12', volume: '3');
    });

    test('parses a bare "012"', () {
      expectParsed('012', number: 12, numberDisplay: '12');
    });

    test('strips the series prefix and the extension', () {
      expectParsed(
        'Hollow Lantern - Ch. 7.cbz',
        seriesName: 'Hollow Lantern',
        number: 7,
        numberDisplay: '7',
      );
    });

    test('canonicalises "Oneshot" and "One-shot"', () {
      expectParsed('Oneshot', numberDisplay: 'Oneshot');
      expectParsed('One-shot', numberDisplay: 'Oneshot');
    });

    test('leaves "Extra 1" unnumbered', () {
      expectParsed('Extra 1', numberDisplay: 'Extra 1');
    });

    test('leaves "Special Edition" as its cleaned name', () {
      expectParsed('Special Edition', numberDisplay: 'Special Edition');
    });

    test('parses "#12"', () {
      expectParsed('#12', number: 12, numberDisplay: '12');
    });

    test('parses "Episode 3"', () {
      expectParsed('Episode 3', number: 3, numberDisplay: '3');
    });

    test('parses a bare decimal "1.5"', () {
      expectParsed('1.5', number: 1.5, numberDisplay: '1.5');
    });

    test('ignores bracketed tags in "Chapter 12 (Digital)"', () {
      expectParsed('Chapter 12 (Digital)', number: 12, numberDisplay: '12');
    });
  });
}
