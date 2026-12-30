import 'package:band_up/core/errors/failure.dart';
import 'package:band_up/core/errors/result.dart';
import 'package:band_up/features/profile/domain/profile.dart';
import 'package:band_up/features/profile/domain/profile_repository.dart';
import 'package:band_up/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockProfileRepository extends Mock implements ProfileRepository {}

final _date = DateTime(2027, 2, 14);
final _profile = Profile(
  name: 'Aarav',
  targetBand: 7.5,
  firstLanguage: 'Hindi',
  testDate: _date,
);

void main() {
  late _MockProfileRepository repo;

  setUpAll(() => registerFallbackValue(_profile));
  setUp(() => repo = _MockProfileRepository());

  ProfileBloc build() => ProfileBloc(repository: repo);

  const editing = ProfileState(status: ProfileStatus.editing);

  group('ProfileStarted', () {
    blocTest<ProfileBloc, ProfileState>(
      'no saved profile: empty form, target 7.0 preselected',
      setUp: () =>
          when(() => repo.get()).thenAnswer((_) async => const Ok(null)),
      build: build,
      act: (b) => b.add(const ProfileStarted()),
      expect: () => [editing],
      verify: (b) => expect(b.state.targetBand, 7.0),
    );

    blocTest<ProfileBloc, ProfileState>(
      'saved profile: fills the form',
      setUp: () => when(() => repo.get()).thenAnswer((_) async => Ok(_profile)),
      build: build,
      act: (b) => b.add(const ProfileStarted()),
      expect: () => [
        ProfileState(
          status: ProfileStatus.editing,
          name: 'Aarav',
          targetBand: 7.5,
          firstLanguage: 'Hindi',
          testDate: _date,
        ),
      ],
    );

    blocTest<ProfileBloc, ProfileState>(
      'unreadable profile: still lets the student edit',
      setUp: () =>
          when(() => repo.get())
              .thenAnswer((_) async => const Err(StorageFailure('corrupt'))),
      build: build,
      act: (b) => b.add(const ProfileStarted()),
      expect: () => [editing],
    );
  });

  group('editing', () {
    blocTest<ProfileBloc, ProfileState>(
      'fields update the state; valid once name and language are set',
      build: build,
      seed: () => editing,
      act: (b) => b
        ..add(const ProfileNameChanged('Aarav'))
        ..add(const ProfileTargetBandSelected(8.0))
        ..add(ProfileTestDateChanged(_date))
        ..add(const ProfileFirstLanguageChanged('Hindi')),
      skip: 3,
      expect: () => [
        ProfileState(
          status: ProfileStatus.editing,
          name: 'Aarav',
          targetBand: 8.0,
          testDate: _date,
          firstLanguage: 'Hindi',
        ),
      ],
      verify: (b) => expect(b.state.isValid, isTrue),
    );

    blocTest<ProfileBloc, ProfileState>(
      'test date can be cleared',
      build: build,
      seed: () => editing.copyWith(testDate: () => _date),
      act: (b) => b.add(const ProfileTestDateChanged(null)),
      expect: () => [editing],
    );

    test('blank name is not valid', () {
      expect(
        editing.copyWith(name: '   ', firstLanguage: 'Hindi').isValid,
        isFalse,
      );
    });
  });

  group('ProfileSubmitted', () {
    final filled = ProfileState(
      status: ProfileStatus.editing,
      name: '  Aarav ',
      targetBand: 7.5,
      firstLanguage: 'Hindi',
      testDate: _date,
    );

    blocTest<ProfileBloc, ProfileState>(
      'saves a trimmed profile, then emits saved',
      setUp: () =>
          when(() => repo.save(any())).thenAnswer((_) async => const Ok(null)),
      build: build,
      seed: () => filled,
      act: (b) => b.add(const ProfileSubmitted()),
      expect: () => [
        filled.copyWith(status: ProfileStatus.saving),
        filled.copyWith(status: ProfileStatus.saved),
      ],
      verify: (_) => verify(() => repo.save(_profile)).called(1),
    );

    blocTest<ProfileBloc, ProfileState>(
      'save failure: error status with the message',
      setUp: () =>
          when(() => repo.save(any()))
              .thenAnswer((_) async => const Err(StorageFailure('disk full'))),
      build: build,
      seed: () => filled,
      act: (b) => b.add(const ProfileSubmitted()),
      expect: () => [
        filled.copyWith(status: ProfileStatus.saving),
        filled.copyWith(
          status: ProfileStatus.error,
          errorMessage: () => 'disk full',
        ),
      ],
    );

    blocTest<ProfileBloc, ProfileState>(
      'invalid form: does nothing',
      build: build,
      seed: () => editing,
      act: (b) => b.add(const ProfileSubmitted()),
      expect: () => <ProfileState>[],
      verify: (_) => verifyNever(() => repo.save(any())),
    );
  });
}
