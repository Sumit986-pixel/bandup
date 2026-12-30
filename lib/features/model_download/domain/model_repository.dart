import '../../../core/ai/model_catalog.dart';
import '../../../core/errors/result.dart';
import 'download_progress.dart';

/// Downloads, verifies and loads the on-device models.
abstract interface class ModelRepository {
  /// True when every file of [spec] is on disk and has passed [verify].
  Future<bool> isDownloaded(ModelSpec spec);

  /// Downloads [spec]'s missing files, resuming partial ones. Cancel the
  /// subscription to pause; calling again resumes where it stopped.
  /// Errors arrive as [Failure]s on the stream.
  Stream<DownloadProgress> download(ModelSpec spec);

  /// Checks each downloaded file's SHA-256. A file that does not match is
  /// deleted (so the next [download] starts it again) and an `Err` returned.
  Future<Result<void>> verify(ModelSpec spec);

  /// Registers [spec] with the on-device runtime and loads it once.
  Future<Result<void>> load(ModelSpec spec);

  /// Bytes the downloaded models (and partial downloads) take on disk.
  Future<int> bytesOnDisk();

  /// Unloads every model and deletes all model files. The next test goes
  /// through Device check and the download again.
  Future<Result<void>> deleteAll();
}
