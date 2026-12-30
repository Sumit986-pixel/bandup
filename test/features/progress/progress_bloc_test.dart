import 'package:band_up/core/errors/failure.dart';
import 'package:band_up/core/errors/result.dart';
import 'package:band_up/exams/exam_module.dart';
import 'package:band_up/features/mock_test/domain/mock_test_session.dart';
import 'package:band_up/features/profile/domain/profile.dart';
import 'package:band_up/features/profile/domain/profile_repository.dart';
import 'package:band_up/features/progress/presentation/bloc/progress_bloc.dart';
import 'package:band_up/features/results/domain/attempt.dart';
import 'package:band_up/features/results/domain/attempt_repository.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockAttempts extends Mock implements AttemptRepository {}

class _MockProfiles extends Mock implements ProfileRepository {}

Attempt _attempt(
  int day,
  double fluencyMin, {
  TestScope scope = TestScope.full,
  String exam = 'ielts',
}) => Attempt(
  examId: exam,
  completedAt: DateTime(2026, 12, day),
  band: BandRange(fluencyMin, fluencyMin + 0.5),
  scope: scope,
  criteria: [
    CriterionBand(
      name: 'Fluency & Coherence',
      shortName: 'Fluency',
      range: BandRange(fluencyMin, fluencyMin + 0.5),
    ),
  ],
);

void main() {
  late _MockAttempts attempts;
  late _MockProfiles profiles;

  setUp(() {
    attempts = _MockAttempts();
    profiles = _MockProfiles();
    when(() => profiles.get()).thenAnswer(
      (_) async =>
          const Ok(Profile(name: 'A', targetBand: 7.5, firstLanguage: 'Hindi')),
    );
  });

  ProgressBloc build() =>
      ProgressBloc(attempts: attempts, profiles: profiles, examId: 'ielts');

  blocTest<ProgressBloc, ProgressState>(
    'trend uses full mocks only; history has everything, newest first',
    setUp: () => when(() => attempts.all()).thenAnswer(
      (_) async => Ok([
        _attempt(1, 5.0),
        _attempt(2, 6.0, scope: TestScope.longTurn),
        _attempt(3, 5.5),
        _attempt(4, 6.0),
        _attempt(5, 6.5),
        _attempt(6, 4.0, exam: 'toefl'),
      ]),
    ),
    build: build,
    act: (b) => b.add(const ProgressStarted()),
    verify: (b) {
      final s = b.state as ProgressLoaded;
      expect(s.target, 7.5);
      expect(s.fullMocks.map((a) => a.completedAt.day), [1, 3, 4, 5]);
      expect(s.history.map((a) => a.completedAt.day), [5, 4, 3, 2, 1]);
      // Last 3 full mocks: 5.5, 6.0, 6.5 → 6.0; maxes 6.0, 6.5, 7.0 → 6.5.
      expect(s.averages.single.range, const BandRange(6.0, 6.5));
    },
  );

  blocTest<ProgressBloc, ProgressState>(
    'no attempts: empty',
    setUp: () =>
        when(() => attempts.all()).thenAnswer((_) async => const Ok([])),
    build: build,
    act: (b) => b.add(const ProgressStarted()),
    verify: (b) => expect((b.state as ProgressLoaded).isEmpty, isTrue),
  );

  blocTest<ProgressBloc, ProgressState>(
    'storage error',
    setUp: () =>
        when(() => attempts.all())
            .thenAnswer((_) async => const Err(StorageFailure('hive'))),
    build: build,
    act: (b) => b.add(const ProgressStarted()),
    expect: () => const [
      ProgressLoading(),
      ProgressError(StorageFailure('hive')),
    ],
  );
}
