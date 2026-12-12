// Builds the daily quote asset from the curated list of public-domain
// quotes. Run from the repository root after editing the list:
//
//   dart run tool/quotes/build_quotes.dart
//
// It reads tool/quotes/quotes.txt, checks every row and writes
// assets/quotes/quotes.json, which ships in the app (nothing is fetched at
// runtime). A row it refuses stops the build, naming the line.
import 'dart:convert';
import 'dart:io';

import 'package:cubodoro/domain/models/quote.dart';

/// The curated list the script reads.
const sourcePath = 'tool/quotes/quotes.txt';

/// The asset the script writes.
const assetPath = 'assets/quotes/quotes.json';

/// Works published from this year on may still be under copyright in the
/// United States; every quote must come from an earlier one.
const firstUnsafePublicationYear = 1929;

/// Authors who died in this year or later are still under copyright in
/// life-plus-70 countries (as of 2026); every author must have died earlier.
const firstUnsafeDeathYear = 1956;

/// The longest quote, in characters, that fits the quote card.
const maxTextLength = 200;

/// The columns of the curated list, separated by |, in order. A first line
/// starting with `author` is the header; `#` starts a comment line.
///
/// `died` is the author's year of death (negative for BC), `work` the
/// published work the words are taken from (and the translation, for a
/// translated work), `published` the year that edition was published.
const columns = ['author', 'died', 'work', 'published', 'text'];

/// Checks every row of the curated [list] and turns it into quotes, in
/// order. Throws a [FormatException] naming the line of the first row it
/// refuses.
List<Quote> buildQuotes(String list) {
  final quotes = <Quote>[];
  final seen = <String, int>{};
  final lines = const LineSplitter().convert(list);
  for (var index = 0; index < lines.length; index++) {
    final line = lines[index];
    final number = index + 1;
    if (line.trim().isEmpty || line.startsWith('#')) continue;
    if (index == 0 && line.startsWith('author')) continue;
    final quote = _quoteOf(line, number);
    if (seen[quote.id] case final first?) {
      throw FormatException('line $number repeats the quote on line $first');
    }
    seen[quote.id] = number;
    quotes.add(quote);
  }
  return quotes;
}

/// The asset's contents for [quotes]: a JSON list, one quote per line.
String quotesJson(List<Quote> quotes) =>
    '[\n${quotes.map((quote) => jsonEncode(quote.toJson())).join(',\n')}\n]\n';

Quote _quoteOf(String line, int number) {
  Never refuse(String why) => throw FormatException('line $number $why');

  final fields = line.split('|').map((field) => field.trim()).toList();
  if (fields.length != columns.length) {
    refuse('has ${fields.length} fields, not ${columns.length}');
  }
  final [author, diedText, work, publishedText, text] = fields;
  for (final (name, value) in [
    ('author', author),
    ('work', work),
    ('text', text),
  ]) {
    if (value.isEmpty) refuse('has no $name');
  }
  final died = int.tryParse(diedText) ?? refuse('has no year of death');
  final published =
      int.tryParse(publishedText) ?? refuse('has no year of publication');
  if (published >= firstUnsafePublicationYear) {
    refuse('cites a work published in $published, too recent');
  }
  if (died >= firstUnsafeDeathYear) {
    refuse('cites an author who died in $died, too recent');
  }
  if (text.length > maxTextLength) {
    refuse('is ${text.length} characters, over $maxTextLength');
  }
  return Quote(
    id: _idOf(text),
    text: text,
    author: author,
    source: '$work ($published)',
  );
}

/// A short id that stays the same while the words do: the 32-bit FNV-1a
/// hash of [text], in hex.
String _idOf(String text) {
  var hash = 0x811C9DC5;
  for (final byte in utf8.encode(text)) {
    hash = ((hash ^ byte) * 0x01000193) & 0xFFFFFFFF;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}

void main() {
  final quotes = buildQuotes(File(sourcePath).readAsStringSync());
  File(assetPath)
    ..createSync(recursive: true)
    ..writeAsStringSync(quotesJson(quotes));
  stdout.writeln('Wrote ${quotes.length} quotes to $assetPath.');
}
