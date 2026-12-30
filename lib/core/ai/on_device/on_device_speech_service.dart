import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../errors/failure.dart';
import '../../errors/result.dart';
import '../incremental_transcriber.dart';
import '../speech_service.dart';
import '../wav.dart';
import 'edge_ai_model_runtime.dart';

/// Whisper Base on the phone. Whisper reads 30-second windows, so longer
/// answers (Part 2 runs up to 2 minutes) are transcribed window by window.
final class OnDeviceSpeechService implements SpeechService {
  OnDeviceSpeechService(this._runtime);

  final EdgeAiModelRuntime _runtime;

  static const sampleRate = 16000;

  static final _windowBytes = sampleRate * 2 * SpeechService.window.inSeconds;

  static final _soundTag = RegExp(r'\([^)]*\)|\[[^\]]*\]|\*[^*]*\*');

  /// Removes what Whisper invents for non-speech: "(train rumbling)",
  /// "[Music]", "*laughs*" (seen in the accuracy eval), and stray quotes.
  @visibleForTesting
  static String cleanTranscript(String text) => text
      .replaceAll(_soundTag, ' ')
      .replaceAll(RegExp('["“”]'), '')
      .replaceAllMapped(RegExp(r'\s+([,.!?])'), (m) => m[1]!)
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  /// Pads a short window with silence to exactly 30 s.
  ///
  /// Whisper always reads a 30 s input. Passing fewer samples let audio left
  /// over from the previous call fill the rest: the accuracy eval
  /// (eval/README.md) saw a 33 s answer's 3 s tail come back with the first
  /// window's words repeated, and stray words at the end of short answers.
  @visibleForTesting
  static Uint8List padToWindow(Uint8List pcm) {
    if (pcm.length >= _windowBytes) return pcm;
    return Uint8List(_windowBytes)..setRange(0, pcm.length, pcm);
  }

  @override
  Future<Result<Transcript>> transcribe(String audioPath) async {
    final PcmAudio audio;
    try {
      audio = Wav.decode(await File(audioPath).readAsBytes());
    } on FileSystemException catch (e) {
      return Err(StorageFailure('Recording not found: ${e.message}'));
    } on FormatException catch (e) {
      return Err(AiFailure('Unreadable recording: ${e.message}'));
    }
    if (audio.sampleRate != sampleRate || audio.channels != 1) {
      return Err(
        AiFailure(
          'Recording must be 16 kHz mono, got ${audio.sampleRate} Hz '
          'x${audio.channels}',
        ),
      );
    }
    // Exactly the live path (shortened silences, windows cut at pauses).
    return (IncrementalTranscriber(this)..add(audio.samples)).finish();
  }

  @override
  Future<Result<String>> transcribeWindow(Uint8List pcm16kMono) async {
    if (pcm16kMono.isEmpty) return const Ok('');
    try {
      final recognizer = await _runtime.stt();
      final watch = Stopwatch()..start();
      final text = cleanTranscript(
        await recognizer.transcribe(padToWindow(pcm16kMono), language: 'en'),
      );
      // Speed log for tuning on real phones (seconds of audio vs. time taken).
      debugPrint(
        '[Whisper] ${(pcm16kMono.length / (sampleRate * 2)).toStringAsFixed(1)} s '
        'of audio -> ${watch.elapsedMilliseconds} ms on ${_runtime.sttBackend}',
      );
      return Ok(text);
    } on Object catch (e) {
      return Err(AiFailure('Could not transcribe your answer: $e'));
    }
  }
}
