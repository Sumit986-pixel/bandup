import 'dart:typed_data';

enum MicPermission { granted, denied, permanentlyDenied }

/// Records answers as 16 kHz mono 16-bit PCM (what Whisper reads).
abstract interface class AudioRecorderService {
  Future<MicPermission> requestPermission();

  /// Opens the system settings (after a permanent "deny").
  Future<void> openSettings();

  /// Starts recording. The returned stream delivers raw PCM as it is
  /// recorded (so it can be transcribed while the student speaks) and
  /// closes when [stop] is called.
  Future<Stream<Uint8List>> start();

  /// Stops recording and saves everything recorded as a WAV file; returns
  /// its path, or null if nothing was recording.
  Future<String?> stop();

  /// Input level while recording, 0 (silence) to 1 (loud), every ~100 ms.
  Stream<double> levels();

  Future<void> dispose();
}
