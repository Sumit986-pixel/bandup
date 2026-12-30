import 'package:band_up/core/ai/ai_service.dart';
import 'package:band_up/core/ai/speech_service.dart';
import 'package:band_up/core/analytics/analytics_service.dart';
import 'package:band_up/core/errors/failure.dart';
import 'package:band_up/core/errors/result.dart';
import 'package:band_up/exams/exam_module.dart';
import 'package:band_up/exams/ielts/ielts_module.dart';
import 'package:band_up/features/mock_test/domain/mock_test_session.dart';
import 'package:band_up/features/profile/domain/profile.dart';
import 'package:band_up/features/profile/domain/profile_repository.dart';
import 'package:band_up/features/results/domain/attempt.dart';
import 'package:band_up/features/results/domain/attempt_repository.dart';
import 'package:band_up/features/results/domain/pause_counter.dart';
import 'package:band_up/features/results/presentation/bloc/results_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart' hide Answer;

class _MockAttempts extends Mock implements AttemptRepository {}

class _MockProfiles extends Mock implements ProfileRepository {}

class _MockAi extends Mock implements AiService {}

class _MockPauses extends Mock implements PauseCounter {}

class _MockAnalytics extends Mock implements AnalyticsService {}

const _card = CueCard(
  topic: 'Describe a book you enjoyed.',
  prompts: ['what it was', 'when you read it'],
  closing: 'and explain why you enjoyed it.',
);

const _part2Text =
    'The book I want to talk about is Atomic Habits. Um, I read it in my '
    'second year. It is about how small habits make a very big difference '
    'over time, because tiny changes add up. I enjoyed it a lot and I still '
    'use the ideas every day when I study.';

MockTestSession _session({
  bool partTwoOnly = false,
  String part2 = _part2Text,
}) => MockTestSession(
  examId: 'ielts',
  script: MockTestScript(
    interviewQuestions: partTwoOnly ? const [] : const ['Where do you live?'],
    cueCard: _card,
  ),
  scope: partTwoOnly ? TestScope.longTurn : TestScope.full,
  answers: [
    if (!partTwoOnly)
      const Answer(
        part: TestPartKind.interview,
        question: 'Where do you live?',
        audioPath: 'a0.wav',
        transcript: Transcript(
          text: 'I live in Pune, which is a busy city in India.',
          duration: Duration(seconds: 6),
        ),
      ),
    Answer(
      part: TestPartKind.longTurn,
      question: _card.topic,
      audioPath: 'a1.wav',
      transcript: Transcript(
        text: part2,
        duration: const Duration(seconds: 25),
      ),
    ),
  ],
);

const _profile = Profile(name: 'A', targetBand: 7.5, firstLanguage: 'Hindi');

const _feedback = SpeakingFeedback(
  summary: 'Clear.',
  strengths: ['Good example'],
  improvements: ['Explain why you enjoyed it'],
  upgrades: [
    WordUpgrade('very big', 'a profound'),
    WordUpgrade('marvellous', 'superb'), // never said: dropped
  ],
);

void main() {
  late _MockAttempts attempts;
  late _MockProfiles profiles;
  late _MockAi ai;
  late _MockPauses pauses;
  late _MockAnalytics analytics;
  final now = DateTime(2026, 12, 14, 10);

  setUpAll(() {
    registerFallbackValue(
      Attempt(examId: '', completedAt: now, band: const BandRange(5, 6)),
    );
    registerFallbackValue(const IeltsModule());
  });

  setUp(() {
    attempts = _MockAttempts();
    profiles = _MockProfiles();
    ai = _MockAi();
    pauses = _MockPauses();
    analytics = _MockAnalytics();
    when(() => attempts.all()).thenAnswer((_) async => const Ok([]));
    when(() => attempts.add(any())).thenAnswer((_) async => const Ok(null));
    when(() => profiles.get()).thenAnswer((_) async => const Ok(_profile));
    when(() => pauses.countLongPauses(any()))
        .thenAnswer((_) async => const Ok(1));
    when(() => analytics.logEvent(any(), any())).thenAnswer((_) async {});
    when(() => ai.evaluate(any(), any(), task: any(named: 'task')))
        .thenAnswer((_) async => const Ok(_feedback));
  });

  ResultsBloc build(MockTestSession session) => ResultsBloc(
    session: session,
    exam: const IeltsModule(),
    attempts: attempts,
    profiles: profiles,
    ai: ai,
    pauses: pauses,
    analytics: analytics,
    clock: () => now,
  );

  Future<ResultsState> run(
    ResultsBloc bloc,
    bool Function(ResultsState) until,
  ) {
    bloc.add(const ResultsStarted());
    return bloc.stream.firstWhere(until).timeout(const Duration(seconds: 2));
  }

  test('scores in Dart, saves, shows Ready, then adds AI feedback', () async {
    final bloc = build(_session());
    addTearDown(bloc.close);
    final states = <ResultsState>[];
    bloc.stream.listen(states.add);

    final done = await run(
      bloc,
      (s) => s is ResultsReady && s.feedbackStatus == FeedbackStatus.ready,
    ) as ResultsReady;

    expect(states.first, const ResultsAnalyzing());
    expect(
      states.whereType<ResultsReady>().first.feedbackStatus,
      FeedbackStatus.loading, // Results visible before the AI is done
    );
    expect(done.targetBand, 7.5);
    expect(done.attempt.criteria, hasLength(4));
    expect(done.metrics.longPauseCount, 2); // 1 per answer
    expect(done.focusMetrics!.longPauseCount, 1);
    expect(done.focusText, _part2Text);
    expect(done.attempt.part2!.fillers, 1);
    expect(done.headline, startsWith('Your first estimate.'));
    expect(done.feedback!.upgrades, const [
      WordUpgrade('very big', 'a profound'),
    ]);

    final saved =
        verify(() => attempts.add(captureAny())).captured.single as Attempt;
    expect(saved, done.attempt);
    expect(saved.cueCardTopic, _card.topic);
    verify(() => ai.evaluate(_part2Text, any(), task: _card.asText)).called(1);
  });

  test(
    'too little speech: Error offering a re-record, nothing saved',
    () async {
      final bloc = build(_session(partTwoOnly: true, part2: 'Um, books.'));
      addTearDown(bloc.close);
      final s = await run(bloc, (s) => s is ResultsError) as ResultsError;
      expect(s.canRetake, isTrue);
      verifyNever(() => attempts.add(any()));
    },
  );

  test('AI failure is shown and can be retried', () async {
    when(() => ai.evaluate(any(), any(), task: any(named: 'task')))
        .thenAnswer((_) async => const Err(AiFailure('gemma')));
    final bloc = build(_session());
    addTearDown(bloc.close);
    final failed = await run(
      bloc,
      (s) => s is ResultsReady && s.feedbackStatus == FeedbackStatus.failed,
    ) as ResultsReady;
    expect(failed.feedbackError, 'gemma');

    when(() => ai.evaluate(any(), any(), task: any(named: 'task')))
        .thenAnswer((_) async => const Ok(_feedback));
    bloc.add(const ResultsFeedbackRetried());
    final ok = await bloc.stream.firstWhere(
      (s) => s is ResultsReady && s.feedbackStatus == FeedbackStatus.ready,
    );
    expect((ok as ResultsReady).feedbackError, isNull);
  });

  test('re-record compares with the attempt for the same cue card', () async {
    final original = Attempt(
      examId: 'ielts',
      completedAt: DateTime(2026, 12, 7),
      band: const BandRange(5.5, 6.0),
      cueCardTopic: _card.topic,
      part2: const AnswerStats(
        fluency: BandRange(4.0, 4.5),
        wordsPerMinute: 80,
        fillers: 9,
        longPauses: 6,
        talkTime: Duration(seconds: 60),
      ),
    );
    final other = Attempt(
      examId: 'ielts',
      completedAt: DateTime(2026, 12, 8),
      band: const BandRange(6.0, 6.5),
      cueCardTopic: 'Describe a trip.',
      part2: original.part2,
    );
    when(() => attempts.all()).thenAnswer((_) async => Ok([original, other]));

    final bloc = build(_session(partTwoOnly: true));
    addTearDown(bloc.close);
    final s = await run(bloc, (s) => s is ResultsReady) as ResultsReady;
    expect(s.compareWith, original);
    expect(s.attempt.scope, TestScope.longTurn);
    expect(
      s.headline,
      startsWith('Part 2 fluency: Up from 4.0–4.5 last week.'),
    );
  });

  test('saving fails: results still shown, flagged', () async {
    when(() => attempts.add(any()))
        .thenAnswer((_) async => const Err(StorageFailure('disk')));
    final bloc = build(_session());
    addTearDown(bloc.close);
    final s = await run(bloc, (s) => s is ResultsReady) as ResultsReady;
    expect(s.saveFailed, isTrue);
  });

  group('headline', () {
    Attempt full(double min, DateTime at) => Attempt(
      examId: 'ielts',
      completedAt: at,
      band: BandRange(min, min + 0.5),
      criteria: const [
        CriterionBand(
          name: 'F',
          shortName: 'Fluency',
          range: BandRange(5.5, 6.0),
        ),
        CriterionBand(
          name: 'L',
          shortName: 'Vocabulary',
          range: BandRange(6.0, 6.5),
        ),
        CriterionBand(
          name: 'P',
          shortName: 'Pronunciation',
          range: BandRange(5.0, 6.0),
          isEstimate: true, // estimates are never the "fastest win"
        ),
      ],
    );

    test('up from last week, weakest scored criterion', () {
      expect(
        ResultsBloc.headline(
          full(6.0, now),
          previous: full(5.5, DateTime(2026, 12, 5)),
          now: now,
        ),
        'Up from 5.5–6.0 last week. Fluency is your fastest win.',
      );
    });

    test('same day, same band', () {
      expect(
        ResultsBloc.headline(
          full(6.0, now),
          previous: full(6.0, now),
          now: now,
        ),
        startsWith('Same as earlier today.'),
      );
    });
  });
}
