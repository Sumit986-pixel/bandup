import 'dart:io';
import 'dart:isolate';

import '../../../core/ai/wav.dart';
import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../domain/pause_counter.dart';
import 'pause_detector.dart';

/// Reads the answer WAV and counts pauses on a background isolate
/// (a 2-minute answer is ~3.8 MB of samples).
final class WavPauseCounter implements PauseCounter {
  const WavPauseCounter();

  @override
  Future<Result<int>> countLongPauses(String wavPath) async {
    try {
      final count = await Isolate.run(
        () => PauseDetector.countLongPauses(
          Wav.decode(File(wavPath).readAsBytesSync()),
        ),
      );
      return Ok(count);
    } on Object catch (e) {
      return Err(StorageFailure('Could not read the recording: $e'));
    }
  }
}
