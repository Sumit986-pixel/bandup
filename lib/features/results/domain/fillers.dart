/// Finds English filler words in a transcript.
///
/// "um", "uh", "er", "hmm" are always fillers. "like", "you know" and
/// "I mean" are only counted next to a comma, where Whisper puts them when
/// they are used as fillers ("It was, like, huge"); this keeps "I like
/// football" and "Do you know..." out.
abstract final class Fillers {
  static final _pattern = RegExp(
    r'\b(?:u+m+|u+h+|e+r+m*|a+h+|h+m+|m{2,})\b'
    r'|(?<=,\s?)like\b|\blike(?=,)'
    r'|(?<=,\s?)you know\b|\byou know(?=[,.])'
    r'|\bI mean(?=,)',
    caseSensitive: false,
  );

  static final _pureFiller = RegExp(
    r'^(?:u+m+|u+h+|e+r+m*|a+h+|h+m+|m{2,})$',
    caseSensitive: false,
  );

  /// Character ranges of every filler, in order (for highlighting).
  static List<({int start, int end})> find(String text) => [
    for (final m in _pattern.allMatches(text)) (start: m.start, end: m.end),
  ];

  static int count(String text) => _pattern.allMatches(text).length;

  /// True for a single word that is only a sound ("um"), not a real word.
  static bool isPureFiller(String word) => _pureFiller.hasMatch(word);
}
