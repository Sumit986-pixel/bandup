import 'dart:io';

import 'package:band_up/core/errors/failure.dart';
import 'package:band_up/core/errors/result.dart';
import 'package:band_up/exams/exam_module.dart';
import 'package:band_up/features/data_controls/presentation/bloc/data_controls_bloc.dart';
import 'package:band_up/features/mock_test/data/temp_recording_store.dart';
import 'package:band_up/features/mock_test/domain/recording_store.dart';
import 'package:band_up/features/model_download/domain/model_repository.dart';
import 'package:band_up/features/profile/domain/profile_repository.dart';
import 'package:band_up/features/results/domain/attempt.dart';
import 'package:band_up/features/results/domain/attempt_repository.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockModels extends Mock implements ModelRepository {}

class _MockAttempts extends Mock implements AttemptRepository {}

class _MockRecordings extends Mock implements RecordingStore {}

class _MockProfiles extends Mock implements ProfileRepository {}

final _attempt = Attempt(
  examId: 'ielts',
  completedAt: DateTime(2026, 12, 1),
  band: const BandRange(6, 6.5),
);

void main() {
  group('DataControlsBloc', () {
    late _MockModels models;
    late _MockAttempts attempts;
    late _MockRecordings recordings;
    late _MockProfiles profiles;

    setUp(() {
      models = _MockModels();
      attempts = _MockAttempts();
      recordings = _MockRecordings();
      profiles = _MockProfiles();
      when(() => models.bytesOnDisk()).thenAnswer((_) async => 700000000);
      when(() => recordings.bytes()).thenAnswer((_) async => 3000000);
      when(() => attempts.all()).thenAnswer((_) async => Ok([_attempt]));
      when(() => models.deleteAll()).thenAnswer((_) async => const Ok(null));
      when(() => attempts.clear()).thenAnswer((_) async => const Ok(null));
      when(() => recordings.clear(olderThan: any(named: 'olderThan')))
          .thenAnswer((_) async => const Ok(null));
      when(() => profiles.delete()).thenAnswer((_) async => const Ok(null));
    });

    DataControlsBloc build() => DataControlsBloc(
      models: models,
      attempts: attempts,
      recordings: recordings,
      profiles: profiles,
    );

    blocTest<DataControlsBloc, DataControlsState>(
      'measures what is stored',
      build: build,
      act: (b) => b.add(const DataControlsStarted()),
      expect: () => const [
        DataControlsState(
          status: DataStatus.ready,
          modelBytes: 700000000,
          recordingBytes: 3000000,
          attemptCount: 1,
        ),
      ],
    );

    blocTest<DataControlsBloc, DataControlsState>(
      'deleting models refreshes the sizes and reports it',
      build: build,
      seed: () => const DataControlsState(status: DataStatus.ready),
      setUp: () {
        var deleted = false;
        when(() => models.deleteAll()).thenAnswer((_) async {
          deleted = true;
          return const Ok(null);
        });
        when(() => models.bytesOnDisk())
            .thenAnswer((_) async => deleted ? 0 : 700000000);
      },
      act: (b) => b.add(const DataDeleteRequested(DataItem.models)),
      verify: (b) {
        expect(b.state.modelBytes, 0);
        expect(b.state.working, isNull);
        expect(b.state.message, 'AI models deleted.');
        expect(b.state.deletedEverything, isFalse);
        verifyNever(() => attempts.clear());
      },
    );

    blocTest<DataControlsBloc, DataControlsState>(
      'delete everything clears all four and signals a restart',
      build: build,
      seed: () => const DataControlsState(status: DataStatus.ready),
      act: (b) => b.add(const DataDeleteRequested(DataItem.everything)),
      verify: (b) {
        verify(() => recordings.clear()).called(1);
        verify(() => attempts.clear()).called(1);
        verify(() => models.deleteAll()).called(1);
        verify(() => profiles.delete()).called(1);
        expect(b.state.deletedEverything, isTrue);
      },
    );

    blocTest<DataControlsBloc, DataControlsState>(
      'a failure is shown and does not restart the app',
      build: build,
      seed: () => const DataControlsState(status: DataStatus.ready),
      setUp: () =>
          when(() => attempts.clear())
              .thenAnswer((_) async => const Err(StorageFailure('disk full'))),
      act: (b) => b.add(const DataDeleteRequested(DataItem.everything)),
      verify: (b) {
        expect(b.state.message, 'disk full');
        expect(b.state.deletedEverything, isFalse);
      },
    );
  });

  group('TempRecordingStore', () {
    late Directory temp;
    late TempRecordingStore store;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('recordings_test');
      store = TempRecordingStore(root: () async => temp);
    });

    tearDown(() => temp.delete(recursive: true));

    Future<File> recording(String name, {Duration age = Duration.zero}) async {
      final f = File('${await store.directory()}/$name');
      await f.create(recursive: true);
      await f.writeAsBytes(List.filled(100, 1));
      await f.setLastModified(DateTime.now().subtract(age));
      return f;
    }

    test('measures and clears all recordings', () async {
      expect(await store.bytes(), 0);
      await recording('a.wav');
      await recording('b.wav');
      expect(await store.bytes(), 200);
      expect(await store.clear(), isA<Ok<void>>());
      expect(await store.bytes(), 0);
    });

    test('olderThan keeps recent recordings', () async {
      final old = await recording('old.wav', age: const Duration(days: 2));
      final fresh = await recording('fresh.wav');
      await store.clear(olderThan: const Duration(days: 1));
      expect(old.existsSync(), isFalse);
      expect(fresh.existsSync(), isTrue);
    });
  });
}
