import 'dart:convert';
import 'dart:io';

import 'package:cubodoro/domain/models/quote.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/quotes/build_quotes.dart';

/// The quotes build script (#53): it checks the curated list of
/// public-domain quotes and turns it into the bundled asset.
void main() {
  const header = 'author | died | work | published | text';

  String list(List<String> rows) => [header, ...rows].join('\n');

  group('buildQuotes', () {
    test('turns each row into a quote naming its author and source', () {
      const row =
          "Benjamin Franklin | 1790 | Poor Richard's Almanack | 1748 | "
          'Lost time is never found again.';
      final quotes = buildQuotes(list([row]));

      final quote = quotes.single;
      expect(quote.text, 'Lost time is never found again.');
      expect(quote.author, 'Benjamin Franklin');
      expect(quote.source, "Poor Richard's Almanack (1748)");
      expect(quote.id, isNotEmpty);
    });

    test('keeps an id when the list is reordered', () {
      const a = 'Seneca | 65 | Moral Letters to Lucilius | 1917 | A.';
      const b = 'Seneca | 65 | Moral Letters to Lucilius | 1917 | B.';

      final before = buildQuotes(list([a, b]));
      final after = buildQuotes(list([b, a]));

      expect(after.last.id, before.first.id);
      expect(before.first.id, isNot(before.last.id));
    });

    test('skips blank lines and # comments', () {
      final quotes = buildQuotes(
        list([
          '# Franklin',
          '',
          "Benjamin Franklin | 1790 | Poor Richard's Almanack | 1748 | A.",
        ]),
      );

      expect(quotes, hasLength(1));
    });

    for (final (why, row) in [
      ('a missing field', 'Benjamin Franklin | 1790 | Almanack | 1748'),
      ('an empty text', 'Benjamin Franklin | 1790 | Almanack | 1748 |  '),
      ('a work published in 1929 or later', 'A. Writer | 1900 | W | 1929 | T.'),
      (
        'an author dead fewer than 70 years',
        'A. Writer | 1956 | W | 1920 | T.',
      ),
      ('a year that is not a number', 'A. Writer | late | W | 1920 | T.'),
      (
        'a text too long for the card',
        'A. Writer | 1900 | W | 1920 | ${'a' * 201}',
      ),
    ]) {
      test('refuses $why, naming the line', () {
        expect(
          () => buildQuotes(list([row])),
          throwsA(
            isA<FormatException>().having(
              (error) => error.message,
              'message',
              contains('line 2'),
            ),
          ),
        );
      });
    }

    test('refuses the same quote twice', () {
      const row = 'Seneca | 65 | Moral Letters to Lucilius | 1917 | A.';

      expect(() => buildQuotes(list([row, row])), throwsFormatException);
    });
  });

  group('the bundled asset', () {
    final asset = File('assets/quotes/quotes.json').readAsStringSync();
    final curated = File('tool/quotes/quotes.txt').readAsStringSync();

    test('is the build of the curated list (run the script after editing)', () {
      expect(asset, quotesJson(buildQuotes(curated)));
    });

    test('holds at least 365 quotes, a year without a repeat', () {
      final quotes = Quote.listFromJson(asset);

      expect(quotes.length, greaterThanOrEqualTo(365));
      expect(quotes.map((quote) => quote.id).toSet(), hasLength(quotes.length));
    });

    test('is a JSON list of id, text, author and source', () {
      final first = (jsonDecode(asset) as List<Object?>).first;

      expect((first! as Map<String, Object?>).keys, [
        'id',
        'text',
        'author',
        'source',
      ]);
    });
  });
}
