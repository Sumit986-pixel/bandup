import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:band_up/core/ai/model_catalog.dart';
import 'package:band_up/core/ai/model_runtime.dart';
import 'package:band_up/core/errors/failure.dart';
import 'package:band_up/core/errors/result.dart';
import 'package:band_up/features/model_download/data/model_repository_impl.dart';
import 'package:band_up/features/model_download/domain/download_progress.dart';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockRuntime extends Mock implements ModelRuntime {}

/// Serves [files] by name; honours `Range` unless [ignoreRange].
class _FakeServer implements HttpClientAdapter {
  _FakeServer(this.files);

  final Map<String, Uint8List> files;
  bool ignoreRange = false;
  int? failWithStatus;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (failWithStatus case final code?) {
      return ResponseBody.fromString('denied', code);
    }
    final bytes = files[options.uri.pathSegments.last]!;
    final range = options.headers[HttpHeaders.rangeHeader] as String?;
    if (range != null && !ignoreRange) {
      final start = int.parse(range.substring(6, range.length - 1));
      if (start >= bytes.length) return ResponseBody.fromString('', 416);
      return ResponseBody(_chunks(bytes.sublist(start)), 206);
    }
    return ResponseBody(_chunks(bytes), 200);
  }

  Stream<Uint8List> _chunks(Uint8List data) async* {
    const size = 64 * 1024;
    for (var i = 0; i < data.length; i += size) {
      yield data.sublist(i, i + size > data.length ? data.length : i + size);
    }
  }

  @override
  void close({bool force = false}) {}
}

Uint8List _bytes(int length, int seed) =>
    Uint8List.fromList(List.generate(length, (i) => (i * 31 + seed) % 256));

ModelFile _file(String name, Uint8List bytes, {String? sha}) => ModelFile(
  repo: 'test/repo',
  revision: 'abc',
  path: name,
  sizeBytes: bytes.length,
  sha256: sha ?? sha256.convert(bytes).toString(),
);

void main() {
  late Directory root;
  late _MockRuntime runtime;
  late _FakeServer server;
  late ModelRepositoryImpl repo;

  final a = _bytes(300 * 1024, 1);
  final b = _bytes(150 * 1024, 2);
  late ModelSpec spec;

  setUpAll(() => registerFallbackValue(ModelCatalog.speech));

  setUp(() async {
    root = await Directory.systemTemp.createTemp('models_test');
    runtime = _MockRuntime();
    server = _FakeServer({'a.bin': a, 'b.bin': b});
    spec = ModelSpec(
      kind: ModelKind.speech,
      label: 'Speech recognition',
      files: [_file('a.bin', a), _file('b.bin', b)],
    );
    repo = ModelRepositoryImpl(
      dio: Dio()..httpClientAdapter = server,
      runtime: runtime,
      modelsRoot: () async => root,
      modelBaseUrl: 'https://models.test/models-v1',
    );
  });

  tearDown(() async {
    if (root.existsSync()) await root.delete(recursive: true);
  });

  File finalFile(String name) => File('${root.path}/speech/$name');
  File partFile(String name) => File('${root.path}/speech/$name.part');

  test('downloads every file, then verify promotes them', () async {
    expect(await repo.isDownloaded(spec), isFalse);

    final progress = await repo.download(spec).toList();
    expect(
      progress.last,
      DownloadProgress(
        receivedBytes: spec.sizeBytes,
        totalBytes: spec.sizeBytes,
      ),
    );
    // Progress only goes up.
    for (var i = 1; i < progress.length; i++) {
      expect(
        progress[i].receivedBytes,
        greaterThanOrEqualTo(progress[i - 1].receivedBytes),
      );
    }
    expect(await partFile('a.bin').readAsBytes(), a);

    expect(await repo.verify(spec), isA<Ok<void>>());
    expect(await finalFile('a.bin').readAsBytes(), a);
    expect(await finalFile('b.bin').readAsBytes(), b);
    expect(await partFile('a.bin').exists(), isFalse);
    expect(await repo.isDownloaded(spec), isTrue);
  });

  test('resumes a partial file with a Range request', () async {
    await partFile('a.bin').create(recursive: true);
    await partFile('a.bin').writeAsBytes(a.sublist(0, 100 * 1024));

    await repo.download(spec).drain<void>();

    expect(
      server.requests.first.uri.toString(),
      'https://models.test/models-v1/a.bin',
    );
    expect(
      server.requests.first.headers.containsKey(
        HttpHeaders.authorizationHeader,
      ),
      isFalse,
    );
    expect(
      server.requests.first.headers[HttpHeaders.rangeHeader],
      'bytes=${100 * 1024}-',
    );
    expect(await partFile('a.bin').readAsBytes(), a);
  });

  test('server that ignores Range: the file restarts cleanly', () async {
    server.ignoreRange = true;
    await partFile('a.bin').create(recursive: true);
    await partFile('a.bin').writeAsBytes(a.sublist(0, 100 * 1024));

    await repo.download(spec).drain<void>();

    expect(await partFile('a.bin').readAsBytes(), a); // not doubled
  });

  test('pausing (cancelling the stream) keeps the bytes so far', () async {
    final sub = repo.download(spec).listen(null);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await sub.cancel();

    // Resuming completes the same file.
    await repo.download(spec).drain<void>();
    expect(await partFile('a.bin').readAsBytes(), a);
    expect(await partFile('b.bin').readAsBytes(), b);
  });

  test('SHA-256 mismatch: file deleted, Err returned', () async {
    final bad = ModelSpec(
      kind: ModelKind.speech,
      label: 'Speech recognition',
      files: [_file('a.bin', a, sha: '0' * 64)],
    );
    await repo.download(bad).drain<void>();

    final result = await repo.verify(bad);

    expect((result as Err<void>).failure, isA<StorageFailure>());
    expect(await partFile('a.bin').exists(), isFalse);
    expect(await finalFile('a.bin').exists(), isFalse);
  });

  test('404 from the server: NetworkFailure pointing at MODEL_URL', () async {
    server.failWithStatus = 404;
    await expectLater(
      repo.download(spec),
      emitsThrough(
        emitsError(
          isA<NetworkFailure>().having(
            (f) => f.message,
            'message',
            contains('MODEL_URL'),
          ),
        ),
      ),
    );
  });

  test('no MODEL_URL: setup error, nothing requested', () async {
    final noUrl = ModelRepositoryImpl(
      dio: Dio()..httpClientAdapter = server,
      runtime: runtime,
      modelsRoot: () async => root,
      modelBaseUrl: '',
    );
    await expectLater(
      noUrl.download(spec),
      emitsThrough(
        emitsError(
          isA<NetworkFailure>().having(
            (f) => f.message,
            'message',
            contains('MODEL_URL'),
          ),
        ),
      ),
    );
    expect(server.requests, isEmpty);
  });

  test('already verified files are not downloaded again', () async {
    await repo.download(spec).drain<void>();
    await repo.verify(spec);
    server.requests.clear();

    await repo.download(spec).drain<void>();

    expect(server.requests, isEmpty);
  });

  test('load registers the final paths, then warms the model up', () async {
    when(() => runtime.register(any(), any())).thenAnswer((_) async {});
    when(() => runtime.warmUp(any())).thenAnswer((_) async {});
    await repo.download(spec).drain<void>();
    await repo.verify(spec);

    expect(await repo.load(spec), isA<Ok<void>>());

    verify(
      () => runtime.register(spec, {
        'a.bin': finalFile('a.bin').path,
        'b.bin': finalFile('b.bin').path,
      }),
    ).called(1);
    verify(() => runtime.warmUp(spec)).called(1);
  });

  test('a runtime that cannot load the model returns AiFailure', () async {
    when(() => runtime.register(any(), any())).thenAnswer((_) async {});
    when(() => runtime.warmUp(any())).thenThrow(StateError('out of memory'));

    final result = await repo.load(spec);

    expect((result as Err<void>).failure, isA<AiFailure>());
  });

  test('bytesOnDisk counts every model file, partial ones too', () async {
    expect(await repo.bytesOnDisk(), 0);
    (await File('${root.path}/speech/x.bin').create(recursive: true))
        .writeAsBytesSync(List.filled(1000, 1));
    (await File('${root.path}/feedback/y.part').create(recursive: true))
        .writeAsBytesSync(List.filled(500, 1));
    expect(await repo.bytesOnDisk(), 1500);
  });

  test('deleteAll unloads the models first, then deletes the files', () async {
    final calls = <String>[];
    when(() => runtime.unloadAll()).thenAnswer((_) async {
      calls.add('unload');
      // Files must still be there while the models are being closed.
      expect(root.existsSync(), isTrue);
    });
    await File('${root.path}/speech/x.bin').create(recursive: true);

    expect(await repo.deleteAll(), isA<Ok<void>>());
    expect(calls, ['unload']);
    expect(root.existsSync(), isFalse);
    expect(await repo.isDownloaded(spec), isFalse);
  });
}
