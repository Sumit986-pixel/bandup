import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../errors/failure.dart';
import '../errors/result.dart';
import 'silence_compactor.dart';
import 'speech_service.dart';

/// Transcribes an answer while it is being recorded.
///
/// Whisper reads fixed 30-second windows. Instead of waiting for the student
/// to stop and then running every window back to back (a 2-minute answer took
/// ~90 s on a Motorola Edge 50 Neo), each window is queued as soon as it is
/// full. After [finish] only the last, partial window is left.
///
/// Windows run one at a time, in order (one Whisper model). Long silences
/// are shortened first ([SilenceCompactor]); [Transcript.duration] is still
/// the real recording length.
final class IncrementalTranscriber {
  IncrementalTranscriber(
    this._speech, {
    this.sampleRate = 16000,
    Duration window = SpeechService.window,
  }) : _windowBytes = sampleRate * 2 * window.inSeconds;

  final SpeechService _speech;
  final int sampleRate;
  final int _windowBytes;

  /// A tail shorter than this is noise or a breath: Whisper tends to invent
  /// words ("Thank you.") for it, so it is skipped when earlier windows exist.
  static const _minTailBytes = 16000 * 2; // 1 s

  final _compactor = SilenceCompactor();
  final _current = BytesBuilder(copy: false);
  final _results = <Future<Result<String>>>[];
  Future<void> _queue = Future.value();
  int _totalBytes = 0;
  bool _finished = false;

  /// Bytes received so far.
  int get totalBytes => _totalBytes;

  /// Feeds recorded PCM (any chunk size). Full windows start transcribing.
  void add(Uint8List chunk) {
    if (_finished) throw StateError('add() after finish()');
    _totalBytes += chunk.length;
    _current.add(_compactor.add(chunk));
    while (_current.length >= _windowBytes) {
      final all = _current.takeBytes();
      final cut = pauseCut(all, _windowBytes, sampleRate: sampleRate);
      _enqueue(Uint8List.sublistView(all, 0, cut));
      if (all.length > cut) {
        _current.add(Uint8List.sublistView(all, cut));
      }
    }
  }

  /// Transcribes what is left and returns the whole answer.
  Future<Result<Transcript>> finish() async {
    _finished = true;
    _current.add(_compactor.flush());
    final tail = _current.takeBytes();
    final usableTail = tail.length - tail.length % 2; // whole samples only
    if (usableTail > 0 && (usableTail >= _minTailBytes || _results.isEmpty)) {
      _enqueue(Uint8List.sublistView(tail, 0, usableTail));
    }

    final texts = <String>[];
    Failure? firstFailure;
    for (final result in await Future.wait(_results)) {
      switch (result) {
        case Ok(:final value) when value.trim().isNotEmpty:
          texts.add(value.trim());
        case Ok():
          break;
        case Err(:final failure):
          firstFailure ??= failure;
      }
    }
    // Some windows failing still leaves a usable transcript.
    if (texts.isEmpty && firstFailure != null) return Err(firstFailure);
    return Ok(
      Transcript(
        text: texts.join(' '),
        duration: Duration(
          microseconds: _totalBytes * 1000000 ~/ (sampleRate * 2),
        ),
      ),
    );
  }

  /// Where to end a full window: in the middle of the last short pause
  /// (>= 150 ms of quiet) within its final 6 s, else exactly at [maxBytes].
  ///
  /// A hard 30 s cut can split a sentence, and Whisper tends to drop words
  /// on both sides of the cut (accuracy eval: "my uncle is engineer, so he
  /// is very good in maths" lost at a window edge).
  @visibleForTesting
  static int pauseCut(Uint8List pcm, int maxBytes, {int sampleRate = 16000}) {
    final frameBytes = sampleRate * 2 * 30 ~/ 1000; // 30 ms
    final frames = math.min(pcm.length, maxBytes) ~/ frameBytes;
    if (frames < 10) return maxBytes;
    final data = ByteData.sublistView(pcm);
    final rms = List<double>.generate(frames, (f) {
      var sum = 0.0;
      for (var i = 0; i < frameBytes ~/ 2; i++) {
        final s = data.getInt16(f * frameBytes + i * 2, Endian.little);
        sum += s * s;
      }
      return math.sqrt(sum / (frameBytes ~/ 2));
    });
    final sorted = [...rms]..sort();
    final speech = sorted[(sorted.length * 0.9).floor()];
    final quiet = math.max(200.0, speech * 0.1);

    const minQuietFrames = 5; // 150 ms
    final searchFrom = math.max(0, frames - 200); // last 6 s
    var run = 0;
    for (var f = frames - 1; f >= searchFrom; f--) {
      if (rms[f] < quiet) {
        run++;
      } else {
        if (run >= minQuietFrames) {
          // Middle of the pause that starts right after frame f.
          return (f + 1 + run ~/ 2) * frameBytes;
        }
        run = 0;
      }
    }
    return maxBytes;
  }

  void _enqueue(Uint8List window) {
    final done = Completer<Result<String>>();
    _results.add(done.future);
    _queue = _queue.then((_) async {
      try {
        done.complete(await _speech.transcribeWindow(window));
      } on Object catch (e) {
        done.complete(Err(AiFailure('Could not transcribe: $e')));
      }
    });
  }
}
