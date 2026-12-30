import 'dart:math' as math;
import 'dart:typed_data';

import '../../../core/ai/wav.dart';

/// Energy-based silence detection on 16-bit PCM.
abstract final class PauseDetector {
  /// A silence at least this long inside an answer counts as a long pause.
  static const minPause = Duration(milliseconds: 1500);

  static const _frame = Duration(milliseconds: 30);

  /// Peak RMS below this (int16 scale) = nothing was said.
  static const _silentRecording = 300.0;

  /// Long pauses between the first and last spoken frame (silence before
  /// starting or after finishing is not a pause).
  ///
  /// The threshold adapts to each recording: 20% of the way from the quiet
  /// level (10th percentile) to the speaking level (90th percentile), so it
  /// works with background noise and the recorder's auto gain.
  static int countLongPauses(PcmAudio audio) {
    final rms = frameRms(audio);
    if (rms.length < 10) return 0;
    final sorted = [...rms]..sort();
    final quiet = sorted[(sorted.length * 0.1).floor()];
    final loud = sorted[(sorted.length * 0.9).floor()];
    if (loud < _silentRecording) return 0;
    final threshold = quiet + (loud - quiet) * 0.2;

    final first = rms.indexWhere((r) => r >= threshold);
    final last = rms.lastIndexWhere((r) => r >= threshold);
    if (first < 0 || last <= first) return 0;

    final minFrames = minPause.inMilliseconds ~/ _frame.inMilliseconds;
    var pauses = 0, run = 0;
    for (var i = first; i <= last; i++) {
      if (rms[i] < threshold) {
        run++;
      } else {
        if (run >= minFrames) pauses++;
        run = 0;
      }
    }
    return pauses;
  }

  /// Root-mean-square level of each 30 ms frame (first channel only).
  static List<double> frameRms(PcmAudio audio) {
    final data = ByteData.sublistView(audio.samples);
    final step = audio.channels * 2;
    final frameSamples = audio.sampleRate * _frame.inMilliseconds ~/ 1000;
    final total = audio.samples.length ~/ step;
    return [
      for (var start = 0; start + frameSamples <= total; start += frameSamples)
        () {
          var sum = 0.0;
          for (var i = start; i < start + frameSamples; i++) {
            final s = data.getInt16(i * step, Endian.little);
            sum += s * s;
          }
          return math.sqrt(sum / frameSamples);
        }(),
    ];
  }
}
