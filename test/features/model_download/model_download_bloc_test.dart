import 'dart:async';

import 'package:band_up/core/ai/model_catalog.dart';
import 'package:band_up/core/errors/failure.dart';
import 'package:band_up/core/errors/result.dart';
import 'package:band_up/features/model_download/domain/download_progress.dart';
import 'package:band_up/features/model_download/domain/model_repository.dart';
import 'package:band_up/features/model_download/presentation/bloc/model_download_bloc.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockRepo extends Mock implements ModelRepository {}

const _speech = ModelCatalog.speech;
const _voice = ModelCatalog.voice;
const _specs = [_speech, _voice];

ModelProgress _p(
  ModelSpec spec, [
  int bytes = 0,
  ModelStatus status = ModelStatus.waiting,
]) => ModelProgress(spec: spec, receivedBytes: bytes, status: status);

ModelProgress _done(ModelSpec s) => _p(s, s.sizeBytes, ModelStatus.done);

Stream<DownloadProgress> _complete(ModelSpec s) => Stream.value(
  DownloadProgress(receivedBytes: s.sizeBytes, totalBytes: s.sizeBytes),
);

void main() {
  late _MockRepo repo;

  setUpAll(() => registerFallbackValue(_speech));
  setUp(() {
    repo = _MockRepo();
    when(() => repo.isDownloaded(any())).thenAnswer((_) async => false);
    when(() => repo.verify(any())).thenAnswer((_) async => const Ok(null));
    when(() => repo.load(any())).thenAnswer((_) async => const Ok(null));
  });

  ModelDownloadBloc build() =>
      ModelDownloadBloc(repository: repo, specs: _specs);

  test('starts Idle', () => expect(build().state, const ModelDownloadIdle()));

  blocTest<ModelDownloadBloc, ModelDownloadState>(
    'everything already on disk: straight to loading, then Ready',
    setUp: () =>
        when(() => repo.isDownloaded(any())).thenAnswer((_) async => true),
    build: build,
    act: (b) => b.add(const ModelDownloadStarted()),
    expect: () => [
      ModelDownloadLoadingModel([_done(_speech), _done(_voice)]),
      ModelDownloadReady([_done(_speech), _done(_voice)]),
    ],
    verify: (_) {
      verifyNever(() => repo.download(any()));
      verify(() => repo.load(_speech)).called(1);
      verify(() => repo.load(_voice)).called(1);
    },
  );

  blocTest<ModelDownloadBloc, ModelDownloadState>(
    'downloads in order, verifies each, then loads',
    setUp: () {
      when(() => repo.download(_speech)).thenAnswer((_) => _complete(_speech));
      when(() => repo.download(_voice)).thenAnswer((_) => _complete(_voice));
    },
    build: build,
    act: (b) => b.add(const ModelDownloadStarted()),
    wait: const Duration(milliseconds: 50),
    expect: () => [
      ModelDownloadDownloading([
        _p(_speech, 0, ModelStatus.downloading),
        _p(_voice),
      ]),
      ModelDownloadDownloading([
        _p(_speech, _speech.sizeBytes, ModelStatus.downloading),
        _p(_voice),
      ]),
      ModelDownloadDownloading([
        _p(_speech, _speech.sizeBytes, ModelStatus.verifying),
        _p(_voice),
      ]),
      ModelDownloadDownloading([
        _done(_speech),
        _p(_voice, 0, ModelStatus.downloading),
      ]),
      ModelDownloadDownloading([
        _done(_speech),
        _p(_voice, _voice.sizeBytes, ModelStatus.downloading),
      ]),
      ModelDownloadDownloading([
        _done(_speech),
        _p(_voice, _voice.sizeBytes, ModelStatus.verifying),
      ]),
      ModelDownloadLoadingModel([_done(_speech), _done(_voice)]),
      ModelDownloadReady([_done(_speech), _done(_voice)]),
    ],
  );

  group('pause / resume', () {
    late StreamController<DownloadProgress> controller;

    setUp(() {
      // Broadcast: resuming listens to download() again, like the real repo.
      controller = StreamController<DownloadProgress>.broadcast();
      when(() => repo.download(_speech)).thenAnswer((_) => controller.stream);
    });

    blocTest<ModelDownloadBloc, ModelDownloadState>(
      'pause cancels the download and keeps its bytes',
      build: build,
      act: (b) async {
        b.add(const ModelDownloadStarted());
        await Future<void>.delayed(Duration.zero);
        controller.add(
          DownloadProgress(receivedBytes: 1000, totalBytes: _speech.sizeBytes),
        );
        await Future<void>.delayed(Duration.zero);
        b.add(const ModelDownloadPauseToggled());
      },
      wait: const Duration(milliseconds: 20),
      expect: () => [
        ModelDownloadDownloading([
          _p(_speech, 0, ModelStatus.downloading),
          _p(_voice),
        ]),
        ModelDownloadDownloading([
          _p(_speech, 1000, ModelStatus.downloading),
          _p(_voice),
        ]),
        ModelDownloadDownloading([_p(_speech, 1000), _p(_voice)], paused: true),
      ],
      verify: (_) => expect(controller.hasListener, isFalse),
    );

    blocTest<ModelDownloadBloc, ModelDownloadState>(
      'resume starts the same model again',
      build: build,
      act: (b) async {
        b.add(const ModelDownloadStarted());
        await Future<void>.delayed(Duration.zero);
        b.add(const ModelDownloadPauseToggled());
        await Future<void>.delayed(Duration.zero);
        b.add(const ModelDownloadPauseToggled());
      },
      wait: const Duration(milliseconds: 20),
      skip: 2,
      expect: () => [
        ModelDownloadDownloading([
          _p(_speech, 0, ModelStatus.downloading),
          _p(_voice),
        ]),
      ],
      verify: (_) => verify(() => repo.download(_speech)).called(2),
    );
  });

  blocTest<ModelDownloadBloc, ModelDownloadState>(
    'network error: Error state with the failure, row back to waiting',
    setUp: () =>
        when(() => repo.download(_speech))
            .thenAnswer((_) => Stream.error(const NetworkFailure('offline'))),
    build: build,
    act: (b) => b.add(const ModelDownloadStarted()),
    wait: const Duration(milliseconds: 20),
    skip: 1,
    expect: () => [
      ModelDownloadError(const NetworkFailure('offline'), [
        _p(_speech),
        _p(_voice),
      ]),
    ],
  );

  blocTest<ModelDownloadBloc, ModelDownloadState>(
    'checksum mismatch: Error, the row restarts from zero',
    setUp: () {
      when(() => repo.download(_speech)).thenAnswer((_) => _complete(_speech));
      when(() => repo.verify(_speech))
          .thenAnswer((_) async => const Err(StorageFailure('corrupt')));
    },
    build: build,
    act: (b) => b.add(const ModelDownloadStarted()),
    wait: const Duration(milliseconds: 20),
    skip: 3,
    expect: () => [
      ModelDownloadError(const StorageFailure('corrupt'), [
        _p(_speech),
        _p(_voice),
      ]),
    ],
  );

  blocTest<ModelDownloadBloc, ModelDownloadState>(
    'model that cannot load on this phone: Error after loading',
    setUp: () {
      when(() => repo.isDownloaded(any())).thenAnswer((_) async => true);
      when(() => repo.load(_speech))
          .thenAnswer((_) async => const Err(AiFailure('not enough memory')));
    },
    build: build,
    act: (b) => b.add(const ModelDownloadStarted()),
    expect: () => [
      ModelDownloadLoadingModel([_done(_speech), _done(_voice)]),
      ModelDownloadError(const AiFailure('not enough memory'), [
        _done(_speech),
        _done(_voice),
      ]),
    ],
  );

  test('overall progress sums the rows', () {
    final state = ModelDownloadDownloading([_done(_speech), _p(_voice)]);
    expect(state.receivedBytes, _speech.sizeBytes);
    expect(state.totalBytes, _speech.sizeBytes + _voice.sizeBytes);
  });
}
