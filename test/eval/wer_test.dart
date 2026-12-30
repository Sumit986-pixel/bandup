import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/eval/eval_script.dart';
import '../../integration_test/eval/wer.dart';

void main() {
  test('perfect match ignores case, punctuation, fillers, digits', () {
    final r = Wer.compute(
      'Um, I got seventy eight marks. Well-known!',
      'i got 78 marks well known',
    );
    expect(r.wer, 0);
    expect(r.wordAccuracy, 1);
  });

  test('counts substitutions, deletions and insertions', () {
    // Unambiguous alignment: talk→walk (S), "very" missing (D),
    // extra "really" (I).
    final r = Wer.compute(
      'we talk about my very old garden today',
      'we walk about my old garden really today',
    );
    expect(r.referenceWords, 8);
    expect(r.substitutions, 1);
    expect(r.deletions, 1);
    expect(r.insertions, 1);
    expect(r.wer, closeTo(3 / 8, 1e-9));
    expect(r.wordAccuracy, closeTo(6 / 8, 1e-9));
    expect(r.examples, contains('talk→walk'));
  });

  test('script parsing strips say commands and counts long silences', () {
    final s = EvalScript.parse('t9', '''
#voice=Rishi
#rate=115
#level=5.0
#cue=Describe a book you enjoyed reading.
p2|longTurn|Describe a book.|I read it. [[slnc 2000]] It was good. [[slnc 800]] The end.
''');
    expect(s.voice, 'Rishi');
    expect(s.intendedLevel, 5.0);
    final a = s.answers.single;
    expect(a.spoken, 'I read it. It was good. The end.');
    expect(a.insertedLongPauses, 1);
  });
}
