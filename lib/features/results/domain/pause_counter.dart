import '../../../core/errors/result.dart';

/// Counts long silences in a recorded answer (a fluency signal that the
/// transcript alone can't show).
abstract interface class PauseCounter {
  /// [wavPath]: 16 kHz mono 16-bit WAV.
  Future<Result<int>> countLongPauses(String wavPath);
}
