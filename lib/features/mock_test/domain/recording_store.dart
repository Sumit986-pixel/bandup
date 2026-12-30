import '../../../core/errors/result.dart';

/// The recorded answers (WAV files) kept on this phone.
abstract interface class RecordingStore {
  /// Folder the recorder writes answers to.
  Future<String> directory();

  /// Bytes the recordings take.
  Future<int> bytes();

  /// Deletes recordings; with [olderThan], only files older than that.
  Future<Result<void>> clear({Duration? olderThan});
}
