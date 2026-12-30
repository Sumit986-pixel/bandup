import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/ai/model_catalog.dart';
import '../../../core/ai/model_runtime.dart';
import '../../../core/config/app_config.dart';
import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../domain/download_progress.dart';
import '../domain/model_repository.dart';

/// Files live in `<modelsRoot>/<kind>/<file>`. While downloading, a file is
/// `<file>.part`; it is renamed to `<file>` only after its SHA-256 matches,
/// so "final file exists with the right size" means "verified".
final class ModelRepositoryImpl implements ModelRepository {
  ModelRepositoryImpl({
    required this._dio,
    required this._runtime,
    required this._modelsRoot,
    String modelBaseUrl = AppConfig.modelBaseUrl,
    @visibleForTesting Future<String> Function(String path)? hashFile,
  }) : _baseUrl = modelBaseUrl,
       _hashFile = hashFile ?? _sha256InIsolate;

  final Dio _dio;

  /// `MODEL_URL`: the public GitHub release the files are downloaded from.
  final String _baseUrl;
  final ModelRuntime _runtime;
  final Future<Directory> Function() _modelsRoot;
  final Future<String> Function(String path) _hashFile;

  /// Emit progress at most this often (in bytes) to keep the UI cheap.
  static const _progressStep = 512 * 1024;

  @override
  Future<bool> isDownloaded(ModelSpec spec) async {
    for (final f in spec.files) {
      final file = await _final(spec, f);
      if (!await file.exists() || await file.length() != f.sizeBytes) {
        return false;
      }
    }
    return true;
  }

  @override
  Stream<DownloadProgress> download(ModelSpec spec) async* {
    final total = spec.sizeBytes;
    var doneBytes = 0; // bytes of files already complete
    final missingUrl = _baseUrl.isEmpty;

    for (final f in spec.files) {
      final finalFile = await _final(spec, f);
      if (await finalFile.exists() && await finalFile.length() == f.sizeBytes) {
        doneBytes += f.sizeBytes;
        yield DownloadProgress(receivedBytes: doneBytes, totalBytes: total);
        continue;
      }
      final part = File('${finalFile.path}.part');
      await part.parent.create(recursive: true);
      var have = await part.exists() ? await part.length() : 0;
      if (have > f.sizeBytes) {
        await part.delete(); // not this file: start over
        have = 0;
      }
      yield DownloadProgress(
        receivedBytes: doneBytes + have,
        totalBytes: total,
      );
      if (have == f.sizeBytes) {
        doneBytes += f.sizeBytes;
        continue; // fully downloaded earlier, waiting for verify
      }
      if (missingUrl) {
        throw const NetworkFailure(
          'This build has no model address. '
          'Run it with --dart-define=MODEL_URL=...',
        );
      }

      final cancel = CancelToken();
      IOSink? sink;
      try {
        final response = await _dio.getUri<ResponseBody>(
          f.urlIn(_baseUrl),
          cancelToken: cancel,
          options: Options(
            responseType: ResponseType.stream,
            // GitHub answers with a redirect to its file server.
            followRedirects: true,
            headers: {
              if (have > 0) HttpHeaders.rangeHeader: 'bytes=$have-',
            },
            validateStatus: (s) => s == 200 || s == 206 || s == 416,
          ),
        );
        final status = response.statusCode;
        if (status == 416) {
          // Range past the end: the part file is already complete.
          doneBytes += f.sizeBytes;
          continue;
        }
        // 206 = resumed; 200 = server ignored Range, so start the file over.
        final resumed = status == 206;
        if (!resumed) have = 0;
        sink = part.openWrite(
          mode: resumed ? FileMode.writeOnlyAppend : FileMode.writeOnly,
        );

        var lastReported = have;
        await for (final chunk in response.data!.stream) {
          sink.add(chunk);
          have += chunk.length;
          if (have - lastReported >= _progressStep) {
            lastReported = have;
            yield DownloadProgress(
              receivedBytes: doneBytes + have,
              totalBytes: total,
            );
          }
        }
        await sink.flush();
        if (have != f.sizeBytes) {
          // Stream ended early: keep the part file so Resume continues it.
          throw const NetworkFailure(
            'Download was interrupted. Tap Resume to continue.',
          );
        }
        doneBytes += have;
        yield DownloadProgress(receivedBytes: doneBytes, totalBytes: total);
      } on DioException catch (e) {
        if (CancelToken.isCancel(e)) return;
        throw _networkFailure(e);
      } on FileSystemException catch (e) {
        throw StorageFailure('Could not save ${f.fileName}: ${e.message}');
      } finally {
        // Runs on pause too (subscription cancelled): stop the request and
        // keep what was written, so the next download resumes from here.
        cancel.cancel();
        await sink?.close();
      }
    }
  }

  @override
  Future<Result<void>> verify(ModelSpec spec) async {
    for (final f in spec.files) {
      final finalFile = await _final(spec, f);
      if (await finalFile.exists()) continue; // verified earlier
      final part = File('${finalFile.path}.part');
      if (!await part.exists()) {
        return Err(StorageFailure('${f.fileName} is missing. Please retry.'));
      }
      try {
        final actual = await _hashFile(part.path);
        if (actual != f.sha256) {
          await part.delete(); // corrupt or tampered: download it again
          return Err(
            StorageFailure(
              '${spec.label} did not download correctly. Please retry.',
            ),
          );
        }
        await part.rename(finalFile.path);
      } on FileSystemException catch (e) {
        return Err(
          StorageFailure('Could not check ${f.fileName}: ${e.message}'),
        );
      }
    }
    return const Ok(null);
  }

  @override
  Future<Result<void>> load(ModelSpec spec) async {
    try {
      final paths = {
        for (final f in spec.files) f.fileName: (await _final(spec, f)).path,
      };
      await _runtime.register(spec, paths);
      await _runtime.warmUp(spec);
      return const Ok(null);
    } on Object catch (e) {
      return Err(AiFailure('Could not start ${spec.label}: $e'));
    }
  }

  @override
  Future<int> bytesOnDisk() async {
    final root = await _modelsRoot();
    if (!await root.exists()) return 0;
    var total = 0;
    await for (final e in root.list(recursive: true, followLinks: false)) {
      if (e is File) total += await e.length();
    }
    return total;
  }

  @override
  Future<Result<void>> deleteAll() async {
    try {
      // Close the models first: a loaded model keeps reading its file.
      await _runtime.unloadAll();
      final root = await _modelsRoot();
      if (await root.exists()) await root.delete(recursive: true);
      return const Ok(null);
    } on Object catch (e) {
      return Err(StorageFailure('Could not delete the AI models: $e'));
    }
  }

  Future<File> _final(ModelSpec spec, ModelFile f) async {
    final root = await _modelsRoot();
    return File('${root.path}/${spec.kind.name}/${f.fileName}');
  }

  NetworkFailure _networkFailure(DioException e) {
    final code = e.response?.statusCode;
    if (code == 401 || code == 403 || code == 404) {
      // The release is public: these mean a wrong MODEL_URL or a missing file.
      return NetworkFailure(
        'The model server refused the download ($code). Check MODEL_URL.',
      );
    }
    if (code != null) return NetworkFailure('Download failed ($code).');
    return const NetworkFailure(
      'Connection lost. Check your internet and tap Resume.',
    );
  }

  /// SHA-256 of a large file in a background isolate (no UI jank).
  static Future<String> _sha256InIsolate(String path) => Isolate.run(
    () async => (await sha256.bind(File(path).openRead()).first).toString(),
  );
}
