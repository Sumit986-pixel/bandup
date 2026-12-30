import 'dart:convert';
import 'dart:io';

import 'package:band_up/exams/ielts/ielts_scoring.dart';
import 'package:band_up/features/results/domain/speech_analyzer.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/eval/eval_script.dart';

/// Calibration check against the scripted eval answers (eval/tests), each
/// written at a known overall level. Text-only criteria (Vocabulary,
/// Grammar) must land within half a band of that level, and must not go
/// down as the level goes up. Fluency is not checked here: it depends on
/// the audio (pace, pauses), see the on-device eval.
///
/// The levels are the author's judgement, not an examiner's: this guards
/// against regressions, it does not prove the bands are right.
///
/// The same check also runs on Whisper's real transcripts when a phone
/// report is available (see eval/README.md):
///   BANDUP_EVAL_REPORT=/tmp/bandup_eval_report.json fvm flutter test test/eval
void main() {
  final files =
      Directory('eval/tests')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.txt'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  final scripts = [
    for (final f in files)
      EvalScript.parse(
        f.uri.pathSegments.last.replaceAll('.txt', ''),
        f.readAsStringSync(),
      ),
  ];

  double mid(EvalScript s, String criterion) {
    final m = SpeechAnalyzer.analyze(
      text: s.answers.map((a) => a.spoken).join('\n'),
      speakingTime: const Duration(minutes: 4),
    );
    return IeltsScoring.score(m).criteria
        .firstWhere((c) => c.name == criterion)
        .range
        .mid;
  }

  test('higher written level never scores lower', () {
    final byLevel = [...scripts]
      ..sort((a, b) => a.intendedLevel.compareTo(b.intendedLevel));
    for (final name in [IeltsScoring.lexical, IeltsScoring.grammar]) {
      final mids = [for (final s in byLevel) mid(s, name)];
      for (var i = 1; i < mids.length; i++) {
        expect(
          mids[i],
          greaterThanOrEqualTo(mids[i - 1]),
          reason: '$name by level: $mids',
        );
      }
    }
  });

  for (final s in scripts) {
    test('${s.id} (written at ${s.intendedLevel}): vocabulary and grammar', () {
      final m = SpeechAnalyzer.analyze(
        text: s.answers.map((a) => a.spoken).join('\n'),
        speakingTime: const Duration(minutes: 4),
      );
      final report = IeltsScoring.score(m);
      // ignore: avoid_print
      print(
        '${s.id}: variety ${m.wordVariety.toStringAsFixed(3)}, '
        'long ${m.longWordRatio.toStringAsFixed(3)}, '
        'linkers/100 ${m.complexClauseRate.toStringAsFixed(2)}, '
        'clause ${m.meanClauseWords.toStringAsFixed(1)} -> '
        '${report.criteria.map((c) => '${c.shortName} ${c.range}').join(', ')}',
      );
      for (final name in [IeltsScoring.lexical, IeltsScoring.grammar]) {
        final r = report.criteria.firstWhere((c) => c.name == name).range;
        expect(
          r.min - 0.5 <= s.intendedLevel && s.intendedLevel <= r.max + 0.5,
          isTrue,
          reason: '$name $r should be within 0.5 of ${s.intendedLevel}',
        );
      }
    });
  }

  // Whisper's transcripts from an on-device run (optional).
  final reportPath = Platform.environment['BANDUP_EVAL_REPORT'];
  final report = reportPath == null ? null : File(reportPath);
  test(
    'Whisper transcripts: vocabulary and grammar within 0.5 of each level',
    () {
      final data = jsonDecode(report!.readAsStringSync()) as List<dynamic>;
      for (final t in data.cast<Map<String, dynamic>>()) {
        final level = (t['intendedLevel'] as num).toDouble();
        final heard = (t['answers'] as List)
            .cast<Map<String, dynamic>>()
            .map((a) => a['heard'] as String)
            .join('\n');
        final m = SpeechAnalyzer.analyze(
          text: heard,
          speakingTime: const Duration(minutes: 4),
        );
        final bands = IeltsScoring.score(m);
        // ignore: avoid_print
        print(
          '${t['id']} (Whisper): clause ${m.meanClauseWords.toStringAsFixed(1)}'
          ' -> ${bands.criteria.map((c) => '${c.shortName} ${c.range}').join(', ')}',
        );
        for (final name in [IeltsScoring.lexical, IeltsScoring.grammar]) {
          final r = bands.criteria.firstWhere((c) => c.name == name).range;
          expect(
            r.min - 0.5 <= level && level <= r.max + 0.5,
            isTrue,
            reason: '${t['id']} $name $r should be within 0.5 of $level',
          );
        }
      }
    },
    skip: report != null && report.existsSync()
        ? false
        : 'Set BANDUP_EVAL_REPORT to a phone report to check Whisper text',
  );
}
