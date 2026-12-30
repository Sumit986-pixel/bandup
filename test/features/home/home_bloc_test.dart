import 'package:band_up/core/errors/failure.dart';
import 'package:band_up/core/errors/result.dart';
import 'package:band_up/exams/exam_module.dart';
import 'package:band_up/features/home/presentation/bloc/home_bloc.dart';
import 'package:band_up/features/profile/domain/profile.dart';
import 'package:band_up/features/profile/domain/profile_repository.dart';
import 'package:band_up/features/results/domain/attempt.dart';
import 'package:band_up/features/results/domain/attempt_repository.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockProfiles extends Mock implements ProfileRepository {}

class _MockAttempts extends Mock implements AttemptRepository {}

const _profile = Profile(
  name: 'Aarav',
  targetBand: 7.0,
  firstLanguage: 'Hindi',
);

Attempt _attempt(int day, {String exam = 'ielts', double min = 6.0}) => Attempt(
  examId: exam,
  completedAt: DateTime(2026, 12, day),
  band: BandRange(min, min + 0.5),
);

void main() {
  late _MockProfiles profiles;
  late _MockAttempts attempts;

  setUp(() {
    profiles = _MockProfiles();
    attempts = _MockAttempts();
  });

  HomeBloc build() =>
      HomeBloc(profiles: profiles, attempts: attempts, examId: 'ielts');

  test('initial state is HomeLoading', () {
    expect(build().state, const HomeLoading());
  });

  blocTest<HomeBloc, HomeState>(
    'new student: Loaded with no attempts',
    setUp: () {
      when(() => profiles.get()).thenAnswer((_) async => const Ok(_profile));
      when(() => attempts.all()).thenAnswer((_) async => const Ok([]));
    },
    build: build,
    act: (b) => b.add(const HomeStarted()),
    expect: () => const [
      HomeLoading(),
      HomeLoaded(profile: _profile, recentAttempts: []),
    ],
  );

  blocTest<HomeBloc, HomeState>(
    'keeps only the last 5 attempts for this exam, oldest first',
    setUp: () {
      when(() => profiles.get()).thenAnswer((_) async => const Ok(_profile));
      when(() => attempts.all()).thenAnswer(
        (_) async => Ok([
          for (var d = 1; d <= 7; d++) _attempt(d),
          _attempt(8, exam: 'toefl'),
        ]),
      );
    },
    build: build,
    act: (b) => b.add(const HomeStarted()),
    expect: () => [
      const HomeLoading(),
      HomeLoaded(
        profile: _profile,
        recentAttempts: [for (var d = 3; d <= 7; d++) _attempt(d)],
      ),
    ],
    verify: (b) => expect((b.state as HomeLoaded).lastAttempt, _attempt(7)),
  );

  blocTest<HomeBloc, HomeState>(
    'no profile: asks for one',
    setUp: () =>
        when(() => profiles.get()).thenAnswer((_) async => const Ok(null)),
    build: build,
    act: (b) => b.add(const HomeStarted()),
    expect: () => const [HomeLoading(), HomeNeedsProfile()],
    verify: (_) => verifyNever(() => attempts.all()),
  );

  blocTest<HomeBloc, HomeState>(
    'profile read fails: Error',
    setUp: () =>
        when(() => profiles.get())
            .thenAnswer((_) async => const Err(StorageFailure('boom'))),
    build: build,
    act: (b) => b.add(const HomeStarted()),
    expect: () => const [HomeLoading(), HomeError(StorageFailure('boom'))],
  );

  blocTest<HomeBloc, HomeState>(
    'attempts read fails: Error',
    setUp: () {
      when(() => profiles.get()).thenAnswer((_) async => const Ok(_profile));
      when(() => attempts.all())
          .thenAnswer((_) async => const Err(StorageFailure('hive')));
    },
    build: build,
    act: (b) => b.add(const HomeStarted()),
    expect: () => const [HomeLoading(), HomeError(StorageFailure('hive'))],
  );

  test('Attempt JSON round-trips', () {
    final a = _attempt(5, min: 6.5);
    expect(Attempt.fromJson(a.toJson()), a);
  });
}
