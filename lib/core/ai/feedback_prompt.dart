import '../../exams/exam_module.dart';
import 'ai_service.dart';

/// Prompt and parser for the feedback LLM. Gemma 3 1B is small, so the
/// prompt asks for a fixed plain-text layout (more reliable than JSON at this
/// size) and the parser accepts small deviations.
abstract final class FeedbackPrompt {
  /// Keeps prompt + reply inside the 4096-token context (~1.3 tokens/word).
  static const maxTranscriptWords = 1800;

  static String build(String transcript, ExamModule exam, {String? task}) {
    final words = transcript.trim().split(RegExp(r'\s+'));
    final text = words.length > maxTranscriptWords
        ? '${words.take(maxTranscriptWords).join(' ')} …'
        : transcript.trim();
    final taskLine = task == null || task.trim().isEmpty
        ? ''
        : '\nThe student was asked: """${task.trim()}"""\n'
              'If they skipped part of this task, say which part in IMPROVEMENTS.\n';
    return '''
You are a friendly, honest ${exam.name} examiner.
A student answered speaking questions. Give short feedback based on: ${exam.criteria.join(', ')}.
Do not give a band score. Quote the student's words when useful.
The answer was written down by speech recognition, which sometimes drops a
plural "s", changes "I'd" or "I've", or mishears something similar.
Do not comment on spelling, punctuation, plurals or contractions. Focus on
ideas, detail, vocabulary range and how ideas are linked.
Talk to the student as "you", never "the student" or "they".
Each IMPROVEMENTS point is advice for next time and starts with a verb
(Add, Give, Explain, Link, Use). Put praise only in STRENGTHS.
$taskLine
Reply in exactly this format, with exactly two points per list:
SUMMARY: one sentence
IMPROVEMENTS:
- point
- point
STRENGTHS:
- point
- point

Student's answer (transcribed):
"""$text"""''';
  }

  static final _arrow = RegExp(r'\s*(?:->|→|=>|—>)\s*');
  static final _quotes = RegExp('^["“”\'‘’]+|["“”\'‘’.]+\$');

  /// Parses the model's reply. Missing sections come back empty; if the
  /// layout was ignored entirely, the whole reply becomes the summary.
  static SpeakingFeedback parse(String reply) {
    String? summary;
    final strengths = <String>[];
    final improvements = <String>[];
    final upgradeLines = <String>[];
    List<String>? current;

    for (final raw in reply.split('\n')) {
      final line = raw.trim().replaceAll('**', '');
      if (line.isEmpty) continue;
      final upper = line.toUpperCase();
      if (upper.startsWith('SUMMARY')) {
        final s = _unwrap(_afterColon(line));
        summary = _isPlaceholder(s) ? null : s;
        current = null;
      } else if (upper.startsWith('STRENGTH')) {
        current = strengths;
        _addIfText(current, _afterColon(line));
      } else if (upper.startsWith('IMPROVEMENT') ||
          upper.startsWith('TO IMPROVE')) {
        current = improvements;
        _addIfText(current, _afterColon(line));
      } else if (upper.startsWith('BETTER WORD') ||
          upper.startsWith('VOCABULARY')) {
        current = upgradeLines;
        _addIfText(current, _afterColon(line));
      } else if (current != null) {
        _addIfText(
          current,
          line.replaceFirst(RegExp(r'^([-*•]|\d+[.)])\s*'), ''),
        );
      } else {
        summary ??= line;
      }
    }

    if (summary == null && strengths.isEmpty && improvements.isEmpty) {
      summary = reply.trim();
    }
    return SpeakingFeedback(
      summary: summary ?? '',
      strengths: _distinct(_aboutSpeaking(strengths.map(_labelToColon))),
      improvements: _distinct(
        _aboutSpeaking(
          improvements.map(_labelToColon).where((p) => !_isAssessment(p)),
        ),
      ),
      upgrades: [for (final line in upgradeLines) ?_upgrade(line)],
    );
  }

  /// Advice about writing or about things speech recognition gets wrong.
  /// A spoken answer has no spelling or punctuation, and in the read-aloud
  /// test ~45% of Whisper's errors were plurals and contractions: advice on
  /// those would blame the student for the transcriber's mistakes.
  static final _transcriptionTopics = RegExp(
    r'spell|punctuat|comma|capitali[sz]|full stop|typo|plural|'
    r'contraction|apostrophe|transcri',
    caseSensitive: false,
  );

  /// "Fluency – Add examples" → "Fluency: Add examples", so the tip list
  /// shows the criterion as a bold title.
  static String _labelToColon(String point) => point.replaceFirstMapped(
    RegExp(r'^([A-Za-z&]+(?: [A-Za-z&]+){0,3})\s+[–—-]\s+'),
    (m) => '${m[1]}: ',
  );

  /// Gemma 1B sometimes writes an examiner's assessment under IMPROVEMENTS
  /// (phone test: "Fluency – The student can express their ideas smoothly…",
  /// "Coherence – They provide an overall logical structure…"). That is
  /// praise about "the student", not advice, so it is not a thing to fix.
  static bool _isAssessment(String point) {
    final body = point.replaceFirst(RegExp(r'^[^:]{1,40}:\s*'), '');
    if (_thirdPerson.hasMatch(body)) return true;
    return _praise.hasMatch(body) && !_advice.hasMatch(body);
  }

  static final _thirdPerson = RegExp(
    r'\bthe (student|speaker|candidate)\b|^(they|he|she)\b',
    caseSensitive: false,
  );
  static final _praise = RegExp(
    r'\b(well|good|great|clear|clearly|smooth|smoothly|logical|appropriate|'
    r'effective|effectively|excellent|strong|nice|understandable|confident|'
    r'fluent|fluently|natural|naturally)\b',
    caseSensitive: false,
  );
  static final _advice = RegExp(
    r'\b(try|use|add|avoid|could|should|need|more|less|instead|next time|'
    r'give|include|practi[cs]e|work on|focus|vary|explain|expand|extend|'
    r'develop|link|reduce|make|replace|mention|cover|aim|slow|speak)\b',
    caseSensitive: false,
  );

  static List<String> _aboutSpeaking(Iterable<String> points) => [
    for (final p in points)
      if (!_transcriptionTopics.hasMatch(p)) p,
  ];

  /// `"very big" -> "profound"`; null if it isn't a usable pair.
  /// (No longer requested: Gemma 1B never produced usable pairs in the
  /// accuracy eval. Still parsed in case a model writes them.)
  static WordUpgrade? _upgrade(String line) {
    final parts = line.split(_arrow);
    if (parts.length != 2) return null;
    final from = parts[0].trim().replaceAll(_quotes, '').trim();
    final to = parts[1].trim().replaceAll(_quotes, '').trim();
    if (from.isEmpty || to.isEmpty || from.toLowerCase() == to.toLowerCase()) {
      return null;
    }
    return WordUpgrade(from, to);
  }

  static String _afterColon(String line) {
    final i = line.indexOf(':');
    return i < 0 ? '' : line.substring(i + 1).trim();
  }

  static void _addIfText(List<String> list, String text) {
    final t = _unwrap(text);
    if (t.isNotEmpty && !_isPlaceholder(t)) list.add(t);
  }

  /// "[Add a reason.]" → "Add a reason."; "SUMMARY: x" (repeated label) → "x".
  static String _unwrap(String text) {
    var t = text.trim().replaceFirst(
      RegExp(
        r'^(summary|strengths?|improvements?)\s*:\s*',
        caseSensitive: false,
      ),
      '',
    );
    if (t.startsWith('[') && t.endsWith(']')) {
      t = t.substring(1, t.length - 1).trim();
    }
    return t;
  }

  /// Most points kept per list (the screen shows 3 tips in total).
  static const maxPoints = 3;

  /// Gemma 1B sometimes repeats one idea in slightly different words (eval:
  /// the same "I'd have preferred" tip three times). Keeps the first of
  /// near-duplicates (most words shared) and at most [maxPoints].
  static List<String> _distinct(List<String> points) {
    Set<String> words(String s) => {
      for (final w in s.toLowerCase().split(RegExp(r'[^a-z]+')))
        if (w.length > 3) w,
    };
    final kept = <String>[];
    final keptWords = <Set<String>>[];
    for (final p in points) {
      final w = words(p);
      final duplicate = keptWords.any((k) {
        final shared = k.intersection(w).length;
        final smaller = k.length < w.length ? k.length : w.length;
        return smaller > 0 && shared / smaller >= 0.6;
      });
      if (duplicate) continue;
      kept.add(p);
      keptWords.add(w);
      if (kept.length == maxPoints) break;
    }
    return kept;
  }

  /// A small model sometimes copies the template ("One sentence",
  /// "[what went well]", "point") instead of writing feedback.
  static bool _isPlaceholder(String text) {
    final t = text.toLowerCase().replaceAll(RegExp(r'[.\s]+$'), '').trim();
    return t.isEmpty || const {'one sentence', 'point', 'summary'}.contains(t);
  }
}
