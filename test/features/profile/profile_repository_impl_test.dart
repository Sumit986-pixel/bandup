import 'package:band_up/core/errors/failure.dart';
import 'package:band_up/core/errors/result.dart';
import 'package:band_up/features/profile/data/profile_repository_impl.dart';
import 'package:band_up/features/profile/domain/profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockPrefs extends Mock implements SharedPreferencesAsync {}

void main() {
  late _MockPrefs prefs;
  late ProfileRepositoryImpl repo;

  setUp(() {
    prefs = _MockPrefs();
    repo = ProfileRepositoryImpl(prefs);
  });

  final profile = Profile(
    name: 'Aarav',
    targetBand: 7.0,
    firstLanguage: 'Hindi',
    testDate: DateTime(2027, 2, 14),
  );

  test('save then get round-trips the profile', () async {
    String? stored;
    when(() => prefs.setString(ProfileRepositoryImpl.key, any()))
        .thenAnswer((inv) async {
          stored = inv.positionalArguments[1] as String;
        });
    when(() => prefs.getString(ProfileRepositoryImpl.key))
        .thenAnswer((_) async => stored);

    expect(await repo.save(profile), isA<Ok<void>>());
    final result = await repo.get();
    expect((result as Ok<Profile?>).value, profile);
  });

  test('no saved profile returns Ok(null)', () async {
    when(() => prefs.getString(ProfileRepositoryImpl.key))
        .thenAnswer((_) async => null);
    final result = await repo.get();
    expect((result as Ok<Profile?>).value, isNull);
  });

  test('profile without a test date round-trips', () {
    const noDate = Profile(name: 'A', targetBand: 6.5, firstLanguage: 'Other');
    expect(Profile.fromJson(noDate.toJson()), noDate);
  });

  test('corrupt data returns a StorageFailure', () async {
    when(() => prefs.getString(ProfileRepositoryImpl.key))
        .thenAnswer((_) async => '{"name": 42}');
    final result = await repo.get();
    expect((result as Err<Profile?>).failure, isA<StorageFailure>());
  });
}
