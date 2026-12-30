import '../../../exams/exam_module.dart';
import 'fillers.dart';

/// Turns a transcript (+ audio facts) into [SpeechMetrics]. Pure Dart, no AI.
abstract final class SpeechAnalyzer {
  /// Window for the moving-average type/token ratio.
  static const varietyWindow = 50;

  static final _word = RegExp(r"[A-Za-z]+(?:'[A-Za-z]+)?");
  static final _sentenceEnd = RegExp(r'[.!?;]+');

  /// A comma that starts a new clause ("… in commerce, it is my second
  /// year"). Whisper often writes these where a speaker paused for a full
  /// stop, which made sentences look 20–60% longer than in the script
  /// (accuracy eval). Splitting here makes Whisper's text and well-punctuated
  /// text measure about the same.
  static final _commaSplice = RegExp(
    r',\s+(?=(?:i|we|you|he|she|they|it|there|this|that|these|those|my|'
    r'our|people|everybody|everyone|now|also|so|but|then)\b)',
    caseSensitive: false,
  );

  /// Words that open a subordinate or linked clause.
  static const _linkers = {
    'because', 'although', 'though', 'which', 'who', 'whom', 'whose', //
    'when', 'whenever', 'while', 'whereas', 'if', 'unless', 'since', //
    'until', 'whether', 'however', 'therefore', 'despite', 'whereby',
  };

  static SpeechMetrics analyze({
    required String text,
    required Duration speakingTime,
    int longPauses = 0,
  }) {
    final words = [
      for (final m in _word.allMatches(text))
        if (!Fillers.isPureFiller(m[0]!)) m[0]!.toLowerCase(),
    ];
    final minutes = speakingTime.inMilliseconds / 60000;
    final clauses = [
      for (final s in text.replaceAll(_commaSplice, '. ').split(_sentenceEnd))
        if (_word.hasMatch(s)) _word.allMatches(s).length,
    ];

    return SpeechMetrics(
      speakingTime: speakingTime,
      totalWords: words.length,
      wordsPerMinute: minutes <= 0 ? 0 : words.length / minutes,
      fillerCount: Fillers.count(text),
      longPauseCount: longPauses,
      wordVariety: movingTypeTokenRatio(words),
      longWordRatio: words.isEmpty
          ? 0
          : words.where((w) => w.length >= 7).length / words.length,
      complexClauseRate: words.isEmpty
          ? 0
          : words.where(_linkers.contains).length * 100 / words.length,
      meanClauseWords: clauses.isEmpty
          ? 0
          : clauses.reduce((a, b) => a + b) / clauses.length,
    );
  }

  /// MATTR: average distinct/total over every [varietyWindow]-word window.
  /// Short answers fall back to the plain ratio.
  static double movingTypeTokenRatio(List<String> words) {
    if (words.isEmpty) return 0;
    const w = varietyWindow;
    if (words.length <= w) return words.toSet().length / words.length;

    final counts = <String, int>{};
    for (final word in words.take(w)) {
      counts[word] = (counts[word] ?? 0) + 1;
    }
    var sum = counts.length / w;
    for (var i = w; i < words.length; i++) {
      final out = words[i - w];
      final left = counts[out]! - 1;
      if (left == 0) {
        counts.remove(out);
      } else {
        counts[out] = left;
      }
      counts[words[i]] = (counts[words[i]] ?? 0) + 1;
      sum += counts.length / w;
    }
    return sum / (words.length - w + 1);
  }
}
