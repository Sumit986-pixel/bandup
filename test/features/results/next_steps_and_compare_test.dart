import 'package:band_up/core/ai/ai_service.dart';
import 'package:band_up/exams/exam_module.dart';
import 'package:band_up/features/mock_test/domain/mock_test_session.dart';
import 'package:band_up/features/results/domain/attempt.dart';
import 'package:band_up/features/results/domain/attempt_comparison.dart';
import 'package:band_up/features/results/domain/next_steps.dart';
import 'package:flutter_test/flutter_test.dart';

SpeechMetrics _m({
  int fillers = 0,
  double wpm = 130,
  int pauses = 0,
  int seconds = 115,
}) => SpeechMetrics(
  speakingTime: Duration(seconds: seconds),
  totalWords: 200,
  wordsPerMinute: wpm,
  fillerCount: fillers,
  longPauseCount: pauses,
  wordVariety: 0.72,
  longWordRatio: 0.12,
  complexClauseRate: 4,
  meanClauseWords: 12,
);

Attempt _attempt(AnswerStats? part2) => Attempt(
  examId: 'ielts',
  completedAt: DateTime(2026, 12, 9),
  band: const BandRange(6.0, 6.5),
  part2: part2,
);

void main() {
  group('NextSteps', () {
    test('worst measured problem first, then AI advice', () {
      final tips = NextSteps.build(
        _m(fillers: 14),
        feedback: const SpeakingFeedback(
          summary: '',
          strengths: [],
          improvements: ['Cover every prompt: you skipped why you enjoyed it.'],
          upgrades: [WordUpgrade('very big', 'a profound')],
        ),
      );
      expect(tips, const [
        Tip(
          'Cut fillers.',
          'Pause silently instead of “um” or “like” (14 this time).',
        ),
        Tip('Upgrade vocabulary.', '“very big” → “a profound”.'),
        Tip('Cover every prompt.', 'you skipped why you enjoyed it.'),
      ]);
    });

    test('without AI feedback: measured tips only, most serious first', () {
      final tips = NextSteps.build(_m(fillers: 8, wpm: 60, seconds: 40));
      expect(tips.map((t) => t.title), [
        'Use all your time.', // 120/40 = 3.0
        'Keep the words flowing.', // 100/60 = 1.67
        'Cut fillers.', // 4 per 100 / 3 = 1.33
      ]);
    });

    test('a clean answer has nothing measured to fix', () {
      expect(NextSteps.measuredTips(_m()), isEmpty);
    });
  });

  group('AttemptComparison', () {
    const first = AnswerStats(
      fluency: BandRange(5.5, 6.0),
      wordsPerMinute: 112,
      fillers: 14,
      longPauses: 7,
      talkTime: Duration(seconds: 107),
    );
    const second = AnswerStats(
      fluency: BandRange(6.0, 6.5),
      wordsPerMinute: 128,
      fillers: 6,
      longPauses: 4,
      talkTime: Duration(seconds: 118),
    );

    test('rows and verdict match the mockup', () {
      final c = AttemptComparison.of(_attempt(first), _attempt(second))!;
      expect(c.rows, const [
        CompareRow('Fluency', '5.5–6.0', '6.0–6.5', MetricChange.better),
        CompareRow('Words/min', '112', '128', MetricChange.better),
        CompareRow('Fillers', '14', '6', MetricChange.better),
        CompareRow('Long pauses', '7', '4', MetricChange.better),
        CompareRow('Talk time', '1:47', '1:58', MetricChange.better),
      ]);
      expect(
        c.message,
        'Nice. Fewer fillers, a smoother pace and a longer answer moved '
        'fluency up half a band.',
      );
      expect(c.improved, isTrue);
    });

    test('worse second attempt', () {
      final c = AttemptComparison.of(_attempt(second), _attempt(first))!;
      expect(c.improved, isFalse);
      expect(c.rows.first.change, MetricChange.worse);
    });

    test('no Part 2 numbers: nothing to compare', () {
      expect(AttemptComparison.of(_attempt(null), _attempt(second)), isNull);
    });
  });

  test('Attempt JSON round-trips with criteria and Part 2 stats', () {
    final a = Attempt(
      examId: 'ielts',
      completedAt: DateTime(2026, 12, 9, 10),
      band: const BandRange(6.0, 6.5),
      criteria: const [
        CriterionBand(
          name: 'Pronunciation',
          shortName: 'Pronunciation',
          range: BandRange(6.0, 7.0),
          isEstimate: true,
        ),
      ],
      scope: TestScope.longTurn,
      cueCardTopic: 'Describe a book.',
      part2: const AnswerStats(
        fluency: BandRange(5.5, 6.0),
        wordsPerMinute: 112,
        fillers: 14,
        longPauses: 7,
        talkTime: Duration(seconds: 107),
      ),
    );
    expect(Attempt.fromJson(a.toJson()), a);
  });

  test('attempts saved before scopes existed still load', () {
    final old = {
      'examId': 'ielts',
      'completedAt': '2026-12-09T10:00:00.000',
      'bandMin': 6.0,
      'bandMax': 6.5,
      'partTwoOnly': true,
    };
    expect(Attempt.fromJson(old).scope, TestScope.longTurn);
    expect(Attempt.fromJson({...old, 'partTwoOnly': false}).isFullMock, isTrue);
  });
}
