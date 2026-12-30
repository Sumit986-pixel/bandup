import 'dart:typed_data';

/// Raw 16-bit little-endian PCM plus its format.
class PcmAudio {
  const PcmAudio(this.samples, {required this.sampleRate, this.channels = 1});

  final Uint8List samples;
  final int sampleRate;
  final int channels;

  Duration get duration => Duration(
    microseconds: samples.length * 1000000 ~/ (sampleRate * channels * 2),
  );
}

/// Minimal WAV (RIFF/PCM) reader and writer; enough for speech audio.
abstract final class Wav {
  /// Parses a 16-bit PCM WAV. Throws [FormatException] for anything else.
  /// Walks the chunks, so extra chunks (LIST, fact) before `data` are fine.
  static PcmAudio decode(Uint8List bytes) {
    if (bytes.length < 12 ||
        _ascii(bytes, 0, 4) != 'RIFF' ||
        _ascii(bytes, 8, 4) != 'WAVE') {
      throw const FormatException('Not a WAV file');
    }
    final data = ByteData.sublistView(bytes);
    int? sampleRate, channels, bits;
    var offset = 12;
    while (offset + 8 <= bytes.length) {
      final id = _ascii(bytes, offset, 4);
      final size = data.getUint32(offset + 4, Endian.little);
      final body = offset + 8;
      if (id == 'fmt ') {
        final format = data.getUint16(body, Endian.little);
        if (format != 1) {
          throw FormatException('Unsupported WAV encoding $format (need PCM)');
        }
        channels = data.getUint16(body + 2, Endian.little);
        sampleRate = data.getUint32(body + 4, Endian.little);
        bits = data.getUint16(body + 14, Endian.little);
      } else if (id == 'data') {
        if (sampleRate == null || channels == null) {
          throw const FormatException('WAV data before fmt chunk');
        }
        if (bits != 16) throw FormatException('Need 16-bit PCM, got $bits');
        // Some recorders write 0 or 0xFFFFFFFF while streaming: clamp.
        final end = (size == 0 || body + size > bytes.length)
            ? bytes.length
            : body + size;
        return PcmAudio(
          Uint8List.sublistView(bytes, body, end),
          sampleRate: sampleRate,
          channels: channels,
        );
      }
      offset = body + size + (size.isOdd ? 1 : 0); // chunks are word-aligned
    }
    throw const FormatException('WAV has no data chunk');
  }

  /// Wraps mono 16-bit PCM in a 44-byte WAV header.
  static Uint8List encode(Uint8List pcm, {required int sampleRate}) {
    const channels = 1, bits = 16;
    final header = ByteData(44)
      ..setUint32(0, 0x52494646) // RIFF
      ..setUint32(4, 36 + pcm.length, Endian.little)
      ..setUint32(8, 0x57415645) // WAVE
      ..setUint32(12, 0x666d7420) // 'fmt '
      ..setUint32(16, 16, Endian.little)
      ..setUint16(20, 1, Endian.little) // PCM
      ..setUint16(22, channels, Endian.little)
      ..setUint32(24, sampleRate, Endian.little)
      ..setUint32(28, sampleRate * channels * bits ~/ 8, Endian.little)
      ..setUint16(32, channels * bits ~/ 8, Endian.little)
      ..setUint16(34, bits, Endian.little)
      ..setUint32(36, 0x64617461) // data
      ..setUint32(40, pcm.length, Endian.little);
    return Uint8List(44 + pcm.length)
      ..setAll(0, header.buffer.asUint8List())
      ..setAll(44, pcm);
  }

  /// Splits PCM into windows of at most [window] (Whisper reads 30 s at a
  /// time). Cuts land on whole samples.
  static List<Uint8List> split(
    PcmAudio audio, {
    Duration window = const Duration(seconds: 30),
  }) {
    final bytesPerWindow =
        audio.sampleRate * audio.channels * 2 * window.inSeconds;
    final pcm = audio.samples;
    return [
      for (var start = 0; start < pcm.length; start += bytesPerWindow)
        Uint8List.sublistView(
          pcm,
          start,
          start + bytesPerWindow > pcm.length
              ? pcm.length
              : start + bytesPerWindow,
        ),
    ];
  }

  static String _ascii(Uint8List b, int start, int length) =>
      String.fromCharCodes(b.sublist(start, start + length));
}
