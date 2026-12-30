import 'dart:typed_data';

import 'package:band_up/core/ai/wav.dart';
import 'package:flutter_test/flutter_test.dart';

Uint8List _pcm(Duration d, {int rate = 16000}) =>
    Uint8List(rate * 2 * d.inMilliseconds ~/ 1000);

void main() {
  test('encode then decode round-trips samples and format', () {
    final pcm = Uint8List.fromList(List.generate(3200, (i) => i % 256));
    final audio = Wav.decode(Wav.encode(pcm, sampleRate: 16000));

    expect(audio.samples, pcm);
    expect(audio.sampleRate, 16000);
    expect(audio.channels, 1);
    expect(audio.duration, const Duration(milliseconds: 100));
  });

  test('skips extra chunks before data (e.g. LIST)', () {
    final wav = Wav.encode(Uint8List(32), sampleRate: 16000);
    final list = Uint8List.fromList([
      ...'LIST'.codeUnits, 4, 0, 0, 0, 1, 2, 3, 4, // 4-byte LIST chunk
    ]);
    final withList = Uint8List.fromList([
      ...wav.sublist(0, 36),
      ...list,
      ...wav.sublist(36),
    ]);

    expect(Wav.decode(withList).samples.length, 32);
  });

  test('rejects non-WAV and non-PCM input', () {
    expect(() => Wav.decode(Uint8List(8)), throwsFormatException);
    final floatWav = Wav.encode(Uint8List(4), sampleRate: 16000)
      ..[20] = 3; // format 3 = IEEE float
    expect(() => Wav.decode(floatWav), throwsFormatException);
  });

  test('split: 70 s of audio becomes 30 s + 30 s + 10 s windows', () {
    final audio = PcmAudio(
      _pcm(const Duration(seconds: 70)),
      sampleRate: 16000,
    );
    final windows = Wav.split(audio);

    expect(windows.map((w) => w.length ~/ (16000 * 2)), [30, 30, 10]);
  });

  test('split: windows cut on whole samples', () {
    final audio = PcmAudio(
      _pcm(const Duration(milliseconds: 30500)),
      sampleRate: 16000,
    );
    for (final w in Wav.split(audio)) {
      expect(w.length.isEven, isTrue);
    }
  });
}
