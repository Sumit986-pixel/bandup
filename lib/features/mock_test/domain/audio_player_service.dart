import 'dart:typed_data';

/// Plays the examiner's voice and the student's recorded answers.
abstract interface class AudioPlayerService {
  /// Plays [wav] and completes when it has finished (or was stopped).
  Future<void> playWav(Uint8List wav);

  /// Plays an audio file on this phone; completes when finished or stopped.
  Future<void> playFile(String path);

  Future<void> stop();

  Future<void> dispose();
}
