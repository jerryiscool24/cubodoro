import 'dart:convert';

import 'package:meta/meta.dart';

/// One of the bundled quotes the daily quote shows: public-domain words
/// with their author and the published work they come from.
@immutable
final class Quote {
  /// Creates the quote [text] by [author], from [source], known by [id].
  const new({
    required this.id,
    required this.text,
    required this.author,
    required this.source,
  });

  /// Reads a quote from its JSON object in the quotes asset. Throws a
  /// [FormatException] if a field is missing or not a string.
  factory fromJson(Map<String, Object?> json) => switch (json) {
    {
      'id': final String id,
      'text': final String text,
      'author': final String author,
      'source': final String source,
    } =>
      Quote(id: id, text: text, author: author, source: source),
    _ => throw FormatException('Not a quote', json),
  };

  /// Reads the quotes asset: a JSON list of quote objects. Throws a
  /// [FormatException] for anything else.
  static List<Quote> listFromJson(String json) => [
    for (final quote in jsonDecode(json) as List<Object?>)
      switch (quote) {
        final Map<String, Object?> object => Quote.fromJson(object),
        _ => throw FormatException('Not a quote', quote),
      },
  ];

  /// Stays the same when the list is edited or reordered, so a quote can
  /// be told apart from the others.
  final String id;

  /// The quote's words.
  final String text;

  /// Who wrote or said it.
  final String author;

  /// The work it was published in, with the year, for example
  /// `Walden (1854)`.
  final String source;

  /// The quote as a JSON object, its fields in the asset's order.
  Map<String, Object?> toJson() => {
    'id': id,
    'text': text,
    'author': author,
    'source': source,
  };

  @override
  bool operator ==(Object other) =>
      other is Quote &&
      other.id == id &&
      other.text == text &&
      other.author == author &&
      other.source == source;

  @override
  int get hashCode => Object.hash(id, text, author, source);
}
