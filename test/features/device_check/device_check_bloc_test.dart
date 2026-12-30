import 'package:band_up/core/ai/model_catalog.dart';
import 'package:band_up/core/errors/failure.dart';
import 'package:band_up/core/errors/result.dart';
import 'package:band_up/core/utils/size_format.dart';
import 'package:band_up/features/device_check/domain/device_info.dart';
import 'package:band_up/features/device_check/domain/device_repository.dart';
import 'package:band_up/features/device_check/domain/device_requirements.dart';
import 'package:band_up/features/device_check/presentation/bloc/device_check_bloc.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockDeviceRepository extends Mock implements DeviceRepository {}

DeviceInfo _device({
  int? sdkInt = 34,
  int ramMb = 5600,
  int storageMb = 18800,
  DeviceConnection connection = DeviceConnection.wifi,
}) => DeviceInfo(
  model: 'Samsung Galaxy A34 5G',
  osName: 'Android',
  osVersion: '14',
  sdkInt: sdkInt,
  cpuArch: 'arm64',
  totalRamMb: ramMb,
  freeStorageMb: storageMb,
  connection: connection,
);

void main() {
  late _MockDeviceRepository repository;

  setUp(() => repository = _MockDeviceRepository());

  DeviceCheckBloc build() => DeviceCheckBloc(repository: repository);

  void stubCheck(Result<DeviceInfo> result) =>
      when(() => repository.check()).thenAnswer((_) async => result);

  test('initial state is DeviceCheckChecking', () {
    expect(build().state, const DeviceCheckChecking());
  });

  group('DeviceCheckRequested', () {
    blocTest<DeviceCheckBloc, DeviceCheckState>(
      'emits Passed when the device meets every gate',
      setUp: () => stubCheck(Ok(_device())),
      build: build,
      act: (bloc) => bloc.add(const DeviceCheckRequested()),
      expect: () => [const DeviceCheckChecking(), DeviceCheckPassed(_device())],
      verify: (_) => verify(() => repository.check()).called(1),
    );

    blocTest<DeviceCheckBloc, DeviceCheckState>(
      'a "3 GB" phone (reports ~2.8 GB) passes',
      setUp: () => stubCheck(Ok(_device(ramMb: 2850))),
      build: build,
      act: (bloc) => bloc.add(const DeviceCheckRequested()),
      expect: () => [
        const DeviceCheckChecking(),
        DeviceCheckPassed(_device(ramMb: 2850)),
      ],
    );

    blocTest<DeviceCheckBloc, DeviceCheckState>(
      'emits Failed(insufficientRam) on a 2 GB phone',
      setUp: () => stubCheck(Ok(_device(ramMb: 1900))),
      build: build,
      act: (bloc) => bloc.add(const DeviceCheckRequested()),
      expect: () => [
        const DeviceCheckChecking(),
        DeviceCheckFailed(
          DeviceCheckFailureReason.insufficientRam,
          _device(ramMb: 1900),
        ),
      ],
    );

    blocTest<DeviceCheckBloc, DeviceCheckState>(
      'emits Failed(insufficientStorage) when free space is below download + headroom',
      setUp: () => stubCheck(Ok(_device(storageMb: 1000))),
      build: build,
      act: (bloc) => bloc.add(const DeviceCheckRequested()),
      expect: () => [
        const DeviceCheckChecking(),
        DeviceCheckFailed(
          DeviceCheckFailureReason.insufficientStorage,
          _device(storageMb: 1000),
        ),
      ],
    );

    blocTest<DeviceCheckBloc, DeviceCheckState>(
      'emits Failed(unsupportedOs) below Android 11',
      setUp: () => stubCheck(Ok(_device(sdkInt: 29))),
      build: build,
      act: (bloc) => bloc.add(const DeviceCheckRequested()),
      expect: () => [
        const DeviceCheckChecking(),
        DeviceCheckFailed(
          DeviceCheckFailureReason.unsupportedOs,
          _device(sdkInt: 29),
        ),
      ],
    );

    blocTest<DeviceCheckBloc, DeviceCheckState>(
      'being offline is not a gate: still Passed',
      setUp: () => stubCheck(Ok(_device(connection: DeviceConnection.offline))),
      build: build,
      act: (bloc) => bloc.add(const DeviceCheckRequested()),
      expect: () => [
        const DeviceCheckChecking(),
        DeviceCheckPassed(_device(connection: DeviceConnection.offline)),
      ],
    );

    blocTest<DeviceCheckBloc, DeviceCheckState>(
      'emits Error when the repository fails',
      setUp: () => stubCheck(const Err(DeviceFailure('boom'))),
      build: build,
      act: (bloc) => bloc.add(const DeviceCheckRequested()),
      expect: () => const [
        DeviceCheckChecking(),
        DeviceCheckError(DeviceFailure('boom')),
      ],
    );

    blocTest<DeviceCheckBloc, DeviceCheckState>(
      'retry after a failure goes back through Checking',
      setUp: () => stubCheck(Ok(_device())),
      build: build,
      seed: () => DeviceCheckFailed(
        DeviceCheckFailureReason.insufficientStorage,
        _device(storageMb: 1000),
      ),
      act: (bloc) => bloc.add(const DeviceCheckRequested()),
      expect: () => [const DeviceCheckChecking(), DeviceCheckPassed(_device())],
    );
  });

  group('DeviceRequirements', () {
    final r = DeviceRequirements();

    // 79 (Whisper + tokenizer) + 584 (Gemma) + 36 (Inflect) = 700 MB.
    test('download size comes from the model catalog (700 MB)', () {
      expect(r.downloadSizeMb, ModelCatalog.totalSizeMb);
      expect(ModelCatalog.totalSizeMb, 700);
    });

    test('storage need matches the mockup ("Needs 1.2 GB")', () {
      expect(formatMb(r.requiredStorageMb), '1.2 GB');
    });

    test('passes at exactly the thresholds', () {
      expect(
        r.evaluate(
          _device(
            sdkInt: 30,
            ramMb: r.minRamMb,
            storageMb: r.requiredStorageMb,
          ),
        ),
        isNull,
      );
    });

    test('iOS (no sdkInt) skips the OS gate', () {
      expect(r.osOk(_device(sdkInt: null)), isTrue);
    });

    test('checks OS before RAM before storage', () {
      expect(
        r.evaluate(_device(sdkInt: 29, ramMb: 1000, storageMb: 0)),
        DeviceCheckFailureReason.unsupportedOs,
      );
      expect(
        r.evaluate(_device(ramMb: 1000, storageMb: 0)),
        DeviceCheckFailureReason.insufficientRam,
      );
    });
  });

  group('formatMb', () {
    test('formats like the mockup', () {
      expect(formatMb(697), '697 MB');
      expect(formatMb(6144), '6 GB');
      expect(formatMb(18842), '18.4 GB');
    });
  });
}
