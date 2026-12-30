import 'dart:math' as math;
import 'dart:typed_data';

/// Shortens long silences in 16-bit mono PCM before it goes to Whisper.
///
/// Whisper Base drops speech next to long silences inside a 30 s window
/// (accuracy eval, eval/README.md: whole sentences before a 2 s pause went
/// missing; one Part 2 answer fell to 56% word accuracy). Keeping at most
/// [keep] of each silence avoids that and packs more speech per window.
///
/// Only Whisper's copy is changed: pauses and words-per-minute are measured
/// on the original recording.
///
/// Streaming: feed chunks of any size to [add]; call [flush] at the end.
final class SilenceCompactor {
  SilenceCompactor({
    this.sampleRate = 16000,
    this.keep = const Duration(milliseconds: 600),
  }) : _frameBytes = sampleRate * 2 * _frameMs ~/ 1000,
       _keepFrames = keep.inMilliseconds ~/ _frameMs;

  final int sampleRate;

  /// Longest stretch of silence passed through.
  final Duration keep;

  static const _frameMs = 30;

  /// Below this RMS (int16 scale) a frame is always silent.
  static const _floor = 200.0;

  /// A frame is silent when quieter than this share of the recent speech
  /// level (the recorder's auto gain changes the absolute level).
  static const _relative = 0.1;

  /// Per-frame decay of the remembered speech level (~30 s half-life).
  static const _decay = 0.9993;

  final int _frameBytes;
  final int _keepFrames;
  Uint8List _carry = Uint8List(0);
  int _silentFrames = 0;
  double _speechLevel = 0;

  /// Bytes left out so far.
  int removedBytes = 0;

  Uint8List add(Uint8List chunk) {
    final all = _carry.isEmpty
        ? chunk
        : (Uint8List(_carry.length + chunk.length)
            ..setAll(0, _carry)
            ..setAll(_carry.length, chunk));
    final usable = all.length - all.length % _frameBytes;
    final data = ByteData.sublistView(all);
    final out = BytesBuilder(copy: false);
    for (var off = 0; off < usable; off += _frameBytes) {
      final rms = _rms(data, off);
      _speechLevel = math.max(rms, _speechLevel * _decay);
      final silent = rms < math.max(_floor, _speechLevel * _relative);
      if (silent) {
        _silentFrames++;
        if (_silentFrames > _keepFrames) {
          removedBytes += _frameBytes;
          continue;
        }
      } else {
        _silentFrames = 0;
      }
      out.add(Uint8List.sublistView(all, off, off + _frameBytes));
    }
    _carry = Uint8List.fromList(Uint8List.sublistView(all, usable));
    return out.takeBytes();
  }

  /// The last partial frame (always kept).
  Uint8List flush() {
    final rest = _carry;
    _carry = Uint8List(0);
    return rest;
  }

  /// Whole buffer at once.
  static Uint8List compact(Uint8List pcm, {int sampleRate = 16000}) {
    final c = SilenceCompactor(sampleRate: sampleRate);
    final body = c.add(pcm);
    final tail = c.flush();
    return tail.isEmpty
        ? body
        : (Uint8List(body.length + tail.length)
            ..setAll(0, body)
            ..setAll(body.length, tail));
  }

  double _rms(ByteData data, int offset) {
    final samples = _frameBytes ~/ 2;
    var sum = 0.0;
    for (var i = 0; i < samples; i++) {
      final s = data.getInt16(offset + i * 2, Endian.little);
      sum += s * s;
    }
    return math.sqrt(sum / samples);
  }
}
