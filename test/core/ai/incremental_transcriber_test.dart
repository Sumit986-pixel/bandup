import 'dart:async';
import 'dart:typed_data';

import 'package:band_up/core/ai/incremental_transcriber.dart';
import 'package:band_up/core/ai/speech_service.dart';
import 'package:band_up/core/errors/failure.dart';
import 'package:band_up/core/errors/result.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records each window it gets and answers "w1", "w2", ...; can be gated so
/// a test controls when transcription "finishes".
class _FakeSpeech implements SpeechService {
  final windows = <int>[]; // window lengths in seconds
  final windowMs = <int>[];
  final gates = <Completer<void>>[];
  bool gated = false;
  Failure? failOn2nd;

  @override
  Future<Result<String>> transcribeWindow(Uint8List pcm) async {
    windows.add(pcm.length ~/ (16000 * 2));
    windowMs.add(pcm.length * 1000 ~/ (16000 * 2));
    final n = windows.length;
    if (gated) {
      final gate = Completer<void>();
      gates.add(gate);
      await gate.future;
    }
    if (n == 2 && failOn2nd != null) return Err(failOn2nd!);
    return Ok('w$n');
  }

  @override
  Future<Result<Transcript>> transcribe(String audioPath) =>
      throw UnimplementedError();
}

/// [s] seconds of "speech": a loud square wave (silence would be shortened
/// by the SilenceCompactor).
Uint8List _seconds(double s) => _signal((16000 * s).round(), 3000);

Uint8List _silence(double s) => Uint8List((16000 * s).round() * 2);

Uint8List _signal(int samples, int amplitude) {
  final d = ByteData(samples * 2);
  for (var i = 0; i < samples; i++) {
    d.setInt16(i * 2, (i ~/ 20).isEven ? amplitude : -amplitude, Endian.little);
  }
  return d.buffer.asUint8List();
}

void main() {
  late _FakeSpeech speech;
  late IncrementalTranscriber t;

  setUp(() {
    speech = _FakeSpeech();
    t = IncrementalTranscriber(speech);
  });

  test('a full window starts transcribing while recording continues', () async {
    speech.gated = true;
    t.add(_seconds(20));
    await Future<void>.delayed(Duration.zero);
    expect(speech.windows, isEmpty); // not a full window yet

    t.add(_seconds(15)); // crosses 30 s
    await Future<void>.delayed(Duration.zero);
    expect(speech.windows, [30]); // started before finish()
  });

  test('2-minute answer: 4 windows in order, joined', () async {
    for (var i = 0; i < 120; i++) {
      t.add(_seconds(1)); // 1 s chunks, like a recorder
    }
    final result = await t.finish();

    expect(speech.windows, [30, 30, 30, 30]);
    expect((result as Ok<Transcript>).value.text, 'w1 w2 w3 w4');
    expect(result.value.duration, const Duration(seconds: 120));
  });

  test('after finish only the remainder is left to transcribe', () async {
    speech.gated = true;
    t.add(_seconds(70)); // 2 full windows queued during "speech"
    final finishing = t.finish(); // + 10 s tail

    await Future<void>.delayed(Duration.zero);
    expect(speech.windows, [30]); // one at a time
    for (var i = 0; i < 3; i++) {
      await Future<void>.delayed(Duration.zero);
      speech.gates[i].complete();
      await Future<void>.delayed(Duration.zero);
    }
    final result = await finishing;
    expect(speech.windows, [30, 30, 10]);
    expect((result as Ok<Transcript>).value.text, 'w1 w2 w3');
  });

  test('short answers are still transcribed', () async {
    t.add(_seconds(0.6));
    final result = await t.finish();
    expect(speech.windows, hasLength(1));
    expect((result as Ok<Transcript>).value.text, 'w1');
  });

  test(
    'a tiny tail after full windows is skipped (no invented words)',
    () async {
      t.add(_seconds(30.4));
      await t.finish();
      expect(speech.windows, [30]);
    },
  );

  test('one failed window keeps the rest of the transcript', () async {
    speech.failOn2nd = const AiFailure('boom');
    t.add(_seconds(90));
    final result = await t.finish();
    expect((result as Ok<Transcript>).value.text, 'w1 w3');
  });

  test('every window failing returns the failure', () async {
    speech.failOn2nd = const AiFailure('boom');
    t = IncrementalTranscriber(_AlwaysFails());
    t.add(_seconds(5));
    expect(await t.finish(), isA<Err<Transcript>>());
  });

  test(
    'long silences are shortened for Whisper; duration stays real',
    () async {
      t
        ..add(_seconds(10))
        ..add(_silence(5)) // a long pause
        ..add(_seconds(10));
      final result = await t.finish();
      // 10 + ~0.6 + 10 s reach Whisper, in one window instead of two.
      expect(speech.windows, [20]);
      expect(
        (result as Ok<Transcript>).value.duration,
        const Duration(seconds: 25),
      );
    },
  );

  test('a full window ends at the last pause, not mid-word', () async {
    t
      ..add(_seconds(27))
      ..add(_silence(0.4)) // short pause at 27–27.4 s
      ..add(_seconds(10));
    await t.finish();
    // Cut in the middle of the pause (~27.2 s); the rest starts window 2.
    expect(speech.windows, hasLength(2));
    expect(speech.windowMs.first, inInclusiveRange(27000, 27400));
    expect(speech.windowMs.reduce((a, b) => a + b), closeTo(37400, 60));
  });

  test('no pause near the end: hard cut at 30 s', () {
    final pcm = _seconds(31);
    expect(
      IncrementalTranscriber.pauseCut(pcm, 16000 * 2 * 30),
      16000 * 2 * 30,
    );
  });

  test('short pauses are kept as they are', () async {
    t
      ..add(_seconds(10))
      ..add(_silence(0.5))
      ..add(_seconds(10));
    await t.finish();
    expect(speech.windowMs, [20500]);
  });

  test('odd byte counts never split a sample', () async {
    t.add(Uint8List(31)); // 15.5 samples
    await t.finish();
    expect(speech.windows, hasLength(1));
  });
}

class _AlwaysFails implements SpeechService {
  @override
  Future<Result<String>> transcribeWindow(Uint8List pcm) async =>
      const Err(AiFailure('no'));

  @override
  Future<Result<Transcript>> transcribe(String audioPath) =>
      throw UnimplementedError();
}
