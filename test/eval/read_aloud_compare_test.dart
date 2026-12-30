import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/eval/eval_script.dart';
import '../../integration_test/eval/wer.dart';

/// Compares a real read-aloud mock test (eval/read_aloud.txt, read by a
/// person in the app) with what Whisper wrote.
///
/// BANDUP_TRANSCRIPTS points to the app's debug log (flutter run output);
/// the `[MockTest] TX n.p` lines are joined per answer, in test order.
///   BANDUP_TRANSCRIPTS=/tmp/bandup_run.log fvm flutter test test/eval/read_aloud_compare_test.dart
void main() {
  final path = Platform.environment['BANDUP_TRANSCRIPTS'];
  final log = path == null ? null : File(path);

  test(
    'read-aloud accuracy',
    () {
      final script = EvalScript.parse(
        'read_aloud',
        File('eval/read_aloud.txt').readAsStringSync(),
      );
      // Last test in the log wins (a log may hold several runs).
      final heard = <int, String>{};
      final tx = RegExp(r'\[MockTest\] TX (\d+)\.(\d+) (.*)$');
      final start = RegExp(r'\[MockTest\] transcript #1 ');
      for (final line in log!.readAsLinesSync()) {
        if (start.hasMatch(line)) heard.clear();
        final m = tx.firstMatch(line);
        if (m == null) continue;
        final n = int.parse(m[1]!);
        heard[n] = '${heard[n] ?? ''}${m[3]}';
      }
      expect(heard, isNotEmpty, reason: 'No transcripts in $path');

      var words = 0, wrong = 0, inserted = 0;
      for (final (i, a) in script.answers.indexed) {
        final hyp = heard[i + 1] ?? '';
        final w = Wer.compute(a.spoken, hyp);
        words += w.referenceWords;
        wrong += w.substitutions + w.deletions;
        inserted += w.insertions;
        // ignore: avoid_print
        print(
          '${a.id.padRight(5)} accuracy ${(w.wordAccuracy * 100).toStringAsFixed(1)}%'
          '  (${w.referenceWords} words, S${w.substitutions} D${w.deletions} '
          'I${w.insertions})  ${w.examples.join('  ')}',
        );
      }
      // ignore: avoid_print
      print(
        'ALL: word accuracy ${((words - wrong) * 100 / words).toStringAsFixed(1)}% '
        'over $words words, WER ${((wrong + inserted) * 100 / words).toStringAsFixed(1)}%',
      );
    },
    skip: log != null && log.existsSync()
        ? false
        : 'Set BANDUP_TRANSCRIPTS to a flutter run log',
  );
}
