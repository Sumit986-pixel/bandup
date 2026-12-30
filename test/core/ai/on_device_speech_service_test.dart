import 'dart:typed_data';

import 'package:band_up/core/ai/on_device/on_device_speech_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const window = 16000 * 2 * 30;

  test('short windows are zero-padded to exactly 30 s', () {
    final pcm = Uint8List.fromList(List.filled(16000 * 2 * 3, 7)); // 3 s
    final padded = OnDeviceSpeechService.padToWindow(pcm);
    expect(padded.length, window);
    expect(padded.sublist(0, pcm.length), pcm);
    expect(padded.sublist(pcm.length).every((b) => b == 0), isTrue);
  });

  test('invented sound tags and stray quotes are removed', () {
    expect(
      OnDeviceSpeechService.cleanTranscript(
        'I repay the loan. (train rumbling) (train engine roaring) [Music]',
      ),
      'I repay the loan.',
    );
    expect(
      OnDeviceSpeechService.cleanTranscript(
        '"Um, there are stalls ," she said',
      ),
      'Um, there are stalls, she said',
    );
  });

  test('a full window is passed through unchanged', () {
    final pcm = Uint8List(window);
    expect(identical(OnDeviceSpeechService.padToWindow(pcm), pcm), isTrue);
  });
}
