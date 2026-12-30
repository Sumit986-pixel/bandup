// On-device accuracy evaluation (not part of the normal test run).
//
// Feeds synthetic answers with KNOWN text (eval/tests/tN.txt, spoken by
// macOS `say`) through the app's real pipeline on the phone: Whisper →
// SpeechAnalyzer → IELTS scoring → Gemma feedback. Reports word accuracy,
// filler and pause detection, how far transcription errors move the bands,
// and Gemma's speed and format compliance.
//
// Setup and run: see eval/README.md.

import 'dart:convert';
import 'dart:io';

import 'package:band_up/core/ai/ai_service.dart';
import 'package:band_up/core/ai/model_catalog.dart';
import 'package:band_up/core/ai/on_device/edge_ai_model_runtime.dart';
import 'package:band_up/core/ai/speech_service.dart';
import 'package:band_up/core/di/injection.dart';
import 'package:band_up/core/errors/result.dart';
import 'package:band_up/exams/exam_module.dart';
import 'package:band_up/exams/ielts/ielts_question_bank.dart';
import 'package:band_up/features/model_download/domain/model_repository.dart';
import 'package:band_up/features/results/data/wav_pause_counter.dart';
import 'package:band_up/features/results/domain/fillers.dart';
import 'package:band_up/features/results/domain/speech_analyzer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';

import 'eval/eval_script.dart';
import 'eval/wer.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('accuracy evaluation', (tester) async {
    await EdgeAiModelRuntime.initializeEngines();
    await setupDi();

    final models = getIt<ModelRepository>();
    for (final spec in [ModelCatalog.speech, ModelCatalog.feedback]) {
      expect(
        await models.isDownloaded(spec),
        isTrue,
        reason: '${spec.label} is not on the phone: download it in the app',
      );
      final loaded = await models.load(spec);
      expect(loaded, isA<Ok<void>>(), reason: '$loaded');
    }

    final speech = getIt<SpeechService>();
    final ai = getIt<AiService>();
    final exam = getIt<ExamModule>();
    const pauses = WavPauseCounter();

    final dir = Directory(
      '${(await getApplicationSupportDirectory()).path}/eval',
    );
    final files =
        dir
            .listSync()
            .whereType<File>()
            .where((f) => RegExp(r't\d+\.txt$').hasMatch(f.path))
            .toList()
          ..sort((a, b) => a.path.compareTo(b.path));
    final scripts = [
      for (final f in files)
        EvalScript.parse(
          f.uri.pathSegments.last.replaceAll('.txt', ''),
          f.readAsStringSync(),
        ),
    ];
    expect(scripts, isNotEmpty, reason: 'No eval scripts in ${dir.path}');
    _log('${scripts.length} tests found in ${dir.path}');

    final report = <Map<String, Object?>>[];
    for (final script in scripts) {
      report.add(await _evaluate(script, dir, speech, ai, exam, pauses));
    }

    final reportFile = File('${dir.path}/report.json')
      ..writeAsStringSync(const JsonEncoder.withIndent(' ').convert(report));
    _log('report saved to ${reportFile.path}');
    _summary(report);
  }, timeout: const Timeout(Duration(hours: 3)));
}

Future<Map<String, Object?>> _evaluate(
  EvalScript script,
  Directory dir,
  SpeechService speech,
  AiService ai,
  ExamModule exam,
  WavPauseCounter pauses,
) async {
  _log(
    '=== ${script.id}: ${script.voice}, ${script.rate} wpm, '
    'written at ~${script.intendedLevel} ===',
  );

  var refWords = 0, subs = 0, dels = 0, ins = 0;
  var audio = Duration.zero, whisperMs = 0;
  var trueFillers = 0, foundFillers = 0, insertedPauses = 0, foundPauses = 0;
  final hypTexts = <String>[], refTexts = <String>[];
  final answers = <Map<String, Object?>>[];
  var part2Text = '';

  for (final a in script.answers) {
    final wav = '${dir.path}/${script.id}/${a.id}.wav';
    final watch = Stopwatch()..start();
    final result = await speech.transcribe(wav);
    watch.stop();
    final Transcript t;
    switch (result) {
      case Ok(:final value):
        t = value;
      case Err(:final failure):
        _log('  ${a.id}: Whisper FAILED: ${failure.message}');
        t = const Transcript(text: '', duration: Duration.zero);
    }
    final w = Wer.compute(a.spoken, t.text);
    final pauseCount = switch (await pauses.countLongPauses(wav)) {
      Ok(:final value) => value,
      Err() => -1,
    };
    final fillersInScript = Fillers.count(a.spoken);
    final fillersHeard = Fillers.count(t.text);

    refWords += w.referenceWords;
    subs += w.substitutions;
    dels += w.deletions;
    ins += w.insertions;
    audio += t.duration;
    whisperMs += watch.elapsedMilliseconds;
    trueFillers += fillersInScript;
    foundFillers += fillersHeard;
    insertedPauses += a.insertedLongPauses;
    foundPauses += pauseCount < 0 ? 0 : pauseCount;
    hypTexts.add(t.text);
    refTexts.add(a.spoken);
    if (a.part == 'longTurn') part2Text = t.text;

    _log(
      '  ${a.id.padRight(5)} ${t.duration.inSeconds.toString().padLeft(3)} s'
      '  acc ${_pct(w.wordAccuracy)}  wer ${_pct(w.wer)}'
      '  fillers $fillersHeard/$fillersInScript'
      '  pauses $pauseCount/${a.insertedLongPauses}'
      '  whisper ${watch.elapsedMilliseconds} ms',
    );
    if (w.examples.isNotEmpty) _log('        ${w.examples.join('  ')}');
    answers.add({
      'id': a.id,
      'seconds': t.duration.inMilliseconds / 1000,
      'wordAccuracy': w.wordAccuracy,
      'wer': w.wer,
      'fillersScript': fillersInScript,
      'fillersHeard': fillersHeard,
      'pausesInserted': a.insertedLongPauses,
      'pausesFound': pauseCount,
      'whisperMs': watch.elapsedMilliseconds,
      'heard': t.text,
      'errors': w.examples,
    });
  }

  // Bands from Whisper's text vs from the perfect text (same audio facts):
  // the difference is what transcription errors cost.
  final hypMetrics = SpeechAnalyzer.analyze(
    text: hypTexts.join('\n'),
    speakingTime: audio,
    longPauses: foundPauses,
  );
  final refMetrics = SpeechAnalyzer.analyze(
    text: refTexts.join('\n'),
    speakingTime: audio,
    longPauses: foundPauses,
  );
  final hypBands = exam.score(hypMetrics);
  final refBands = exam.score(refMetrics);

  final accuracy = refWords == 0 ? 0.0 : (refWords - subs - dels) / refWords;
  final wer = refWords == 0 ? 0.0 : (subs + dels + ins) / refWords;
  _log(
    '  TOTAL $refWords words, ${(audio.inSeconds / 60).toStringAsFixed(1)} '
    'min audio: word accuracy ${_pct(accuracy)}, WER ${_pct(wer)} '
    '(S$subs D$dels I$ins), Whisper ${(whisperMs / 1000).toStringAsFixed(0)} s '
    '= ${(whisperMs / audio.inMilliseconds).toStringAsFixed(2)}x real time',
  );
  _log(
    '  fillers heard $foundFillers of $trueFillers; '
    'long pauses found $foundPauses of $insertedPauses',
  );
  _log('  bands (Whisper text): ${_bands(hypBands)}');
  _log('  bands (perfect text): ${_bands(refBands)}');

  // Gemma on the Part 2 answer, as in the app.
  final card = IeltsQuestionBank.cueCards
      .where((c) => c.topic == script.cueCard)
      .firstOrNull;
  final gemma = Stopwatch()..start();
  final fb = await ai.evaluate(part2Text, exam, task: card?.asText);
  gemma.stop();
  Map<String, Object?> gemmaReport;
  switch (fb) {
    case Ok(value: final f):
      final lower = part2Text.toLowerCase();
      final real = f.upgrades
          .where((u) => lower.contains(u.from.toLowerCase()))
          .length;
      _log(
        '  Gemma ${(gemma.elapsedMilliseconds / 1000).toStringAsFixed(1)} s:'
        ' summary ${f.summary.isNotEmpty ? 'yes' : 'NO'},'
        ' ${f.strengths.length} strengths, ${f.improvements.length} '
        'improvements, upgrades $real/${f.upgrades.length} quote real words',
      );
      _log('    summary: ${f.summary}');
      for (final i in f.improvements) {
        _log('    improve: $i');
      }
      for (final u in f.upgrades) {
        _log('    upgrade: "${u.from}" -> "${u.to}"');
      }
      gemmaReport = {
        'ms': gemma.elapsedMilliseconds,
        'summary': f.summary,
        'strengths': f.strengths,
        'improvements': f.improvements,
        'upgrades': [for (final u in f.upgrades) '${u.from} -> ${u.to}'],
        'upgradesReal': real,
      };
    case Err(:final failure):
      _log(
        '  Gemma FAILED after ${gemma.elapsedMilliseconds} ms: '
        '${failure.message}',
      );
      gemmaReport = {'ms': gemma.elapsedMilliseconds, 'error': failure.message};
  }

  return {
    'id': script.id,
    'voice': script.voice,
    'rate': script.rate,
    'intendedLevel': script.intendedLevel,
    'words': refWords,
    'audioSeconds': audio.inMilliseconds / 1000,
    'whisperMs': whisperMs,
    'wordAccuracy': accuracy,
    'wer': wer,
    'substitutions': subs,
    'deletions': dels,
    'insertions': ins,
    'fillersScript': trueFillers,
    'fillersHeard': foundFillers,
    'pausesInserted': insertedPauses,
    'pausesFound': foundPauses,
    'bandsWhisper': _bandsJson(hypBands),
    'bandsPerfect': _bandsJson(refBands),
    'gemma': gemmaReport,
    'answers': answers,
  };
}

void _summary(List<Map<String, Object?>> report) {
  _log('================ SUMMARY ================');
  var words = 0, wrong = 0;
  for (final r in report) {
    final w = r['words']! as int;
    words += w;
    wrong += (r['substitutions']! as int) + (r['deletions']! as int);
    final whisper = (r['bandsWhisper']! as Map)['overall'];
    final perfect = (r['bandsPerfect']! as Map)['overall'];
    _log(
      '${r['id']} ${(r['voice']! as String).padRight(7)} '
      'level ~${r['intendedLevel']}  acc ${_pct(r['wordAccuracy']! as double)}'
      '  band $whisper (perfect text $perfect)'
      '  fillers ${r['fillersHeard']}/${r['fillersScript']}'
      '  pauses ${r['pausesFound']}/${r['pausesInserted']}'
      '  gemma ${((r['gemma']! as Map)['ms']! as int) ~/ 1000} s',
    );
  }
  _log(
    'ALL: word accuracy ${_pct(words == 0 ? 0 : (words - wrong) / words)} '
    'over $words words',
  );
}

String _bands(BandReport r) =>
    '${r.overall} [${r.criteria.map((c) => '${c.shortName} ${c.range}').join(', ')}]';

Map<String, Object?> _bandsJson(BandReport r) => {
  'overall': '${r.overall}',
  for (final c in r.criteria) c.shortName: '${c.range}',
};

String _pct(double x) => '${(x * 100).toStringAsFixed(1)}%';

// ignore: avoid_print
void _log(String line) => print('EVAL $line');
