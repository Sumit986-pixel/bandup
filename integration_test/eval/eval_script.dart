import 'wer.dart';

/// One scripted answer from `eval/tests/tN.txt`.
class ScriptedAnswer {
  const ScriptedAnswer({
    required this.id,
    required this.part,
    required this.question,
    required this.script,
  });

  final String id;

  /// interview / longTurn / discussion.
  final String part;
  final String question;

  /// Text given to `say`, including `[[slnc N]]` silences.
  final String script;

  String get spoken => Wer.spokenText(script);

  /// Silences of 1.5 s or more that were inserted between words.
  int get insertedLongPauses =>
      RegExp(r'\[\[slnc (\d+)\]\]')
          .allMatches(script)
          .where((m) => int.parse(m[1]!) >= 1500)
          .length;
}

/// One synthetic full test (Part 1, 2 and 3) with known text.
class EvalScript {
  const EvalScript({
    required this.id,
    required this.voice,
    required this.rate,
    required this.intendedLevel,
    required this.cueCard,
    required this.answers,
  });

  final String id;
  final String voice;
  final int rate;

  /// The level the text was written at (author's judgement, not an
  /// examiner's score).
  final double intendedLevel;
  final String cueCard;
  final List<ScriptedAnswer> answers;

  static EvalScript parse(String id, String source) {
    final meta = <String, String>{};
    final answers = <ScriptedAnswer>[];
    for (final line in source.split('\n')) {
      if (line.trim().isEmpty) continue;
      if (line.startsWith('#')) {
        final i = line.indexOf('=');
        meta[line.substring(1, i)] = line.substring(i + 1).trim();
        continue;
      }
      final p = line.split('|');
      answers.add(
        ScriptedAnswer(
          id: p[0],
          part: p[1],
          question: p[2],
          script: p.sublist(3).join('|'),
        ),
      );
    }
    return EvalScript(
      id: id,
      voice: meta['voice'] ?? '?',
      rate: int.tryParse(meta['rate'] ?? '') ?? 0,
      intendedLevel: double.tryParse(meta['level'] ?? '') ?? 0,
      cueCard: meta['cue'] ?? '',
      answers: answers,
    );
  }
}
