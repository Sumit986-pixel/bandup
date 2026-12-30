import 'dart:typed_data';

import 'package:band_up/core/ai/wav.dart';
import 'package:band_up/features/results/data/pause_detector.dart';
import 'package:band_up/features/results/domain/fillers.dart';
import 'package:band_up/features/results/domain/speech_analyzer.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Fillers', () {
    test('counts sounds and comma-marked like / you know / I mean', () {
      const text =
          'Um, the book is, like, great. Uh I read it, you know, last year. '
          'I mean, it was erm good.';
      expect(Fillers.count(text), 6);
    });

    test('ignores real uses of like and you know', () {
      const text =
          'I like football. Do you know my brother? It looks like rain.';
      expect(Fillers.count(text), 0);
    });

    test('find gives ranges for highlighting', () {
      expect(Fillers.find('So um yes'), [(start: 3, end: 5)]);
    });
  });

  group('SpeechAnalyzer', () {
    test('words, pace and fillers (fillers are not words)', () {
      final m = SpeechAnalyzer.analyze(
        text: 'Um I live in Pune. It is a big city because it has jobs.',
        speakingTime: const Duration(seconds: 6),
        longPauses: 1,
      );
      expect(m.totalWords, 13);
      expect(m.fillerCount, 1);
      expect(m.wordsPerMinute, closeTo(130, 0.01));
      expect(m.longPauseCount, 1);
      expect(m.complexClauseRate, closeTo(100 / 13, 0.01)); // "because"
      expect(m.meanClauseWords, closeTo(7, 0.01)); // 5 and 9 tokens
    });

    test('comma splices count as separate clauses', () {
      // Whisper often writes "I study in college, it is my second year".
      final spliced = SpeechAnalyzer.analyze(
        text: 'I study in college, it is my second year.',
        speakingTime: const Duration(seconds: 5),
      );
      final stopped = SpeechAnalyzer.analyze(
        text: 'I study in college. It is my second year.',
        speakingTime: const Duration(seconds: 5),
      );
      expect(spliced.meanClauseWords, stopped.meanClauseWords);
      // A comma inside a clause is not a split.
      final listed = SpeechAnalyzer.analyze(
        text: 'I like rice, pasta and vegetables.',
        speakingTime: const Duration(seconds: 3),
      );
      expect(listed.meanClauseWords, 6);
    });

    test('word variety is length-robust (MATTR)', () {
      final repeated = List.filled(200, 'good');
      expect(
        SpeechAnalyzer.movingTypeTokenRatio(repeated),
        closeTo(0.02, 1e-9),
      );
      final distinct = [for (var i = 0; i < 200; i++) 'w$i'];
      expect(SpeechAnalyzer.movingTypeTokenRatio(distinct), 1.0);
    });

    test('nothing said', () {
      final m = SpeechAnalyzer.analyze(text: '', speakingTime: Duration.zero);
      expect(m.totalWords, 0);
      expect(m.wordsPerMinute, 0);
      expect(m.wordVariety, 0);
    });
  });

  group('PauseDetector', () {
    // 16 kHz: speech = loud square wave, silence = near zero.
    PcmAudio audio(List<(bool, double)> parts) {
      final b = BytesBuilder();
      for (final (loud, seconds) in parts) {
        final n = (16000 * seconds).round();
        final data = ByteData(n * 2);
        for (var i = 0; i < n; i++) {
          final v = loud
              ? ((i ~/ 20).isEven ? 8000 : -8000)
              : (i.isEven ? 30 : -30);
          data.setInt16(i * 2, v, Endian.little);
        }
        b.add(data.buffer.asUint8List());
      }
      return PcmAudio(b.toBytes(), sampleRate: 16000);
    }

    test('counts silences of 1.5 s+ between speech only', () {
      final a = audio([
        (false, 3), // before speaking: not a pause
        (true, 2),
        (false, 2), // pause
        (true, 2),
        (false, 0.5), // short: not a pause
        (true, 2),
        (false, 1.8), // pause
        (true, 1),
        (false, 4), // after finishing: not a pause
      ]);
      expect(PauseDetector.countLongPauses(a), 2);
    });

    test('silent recording has no pauses', () {
      expect(PauseDetector.countLongPauses(audio([(false, 5)])), 0);
    });
  });
}
