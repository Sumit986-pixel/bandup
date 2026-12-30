import 'dart:typed_data';

import 'package:equatable/equatable.dart';

import '../errors/result.dart';

class Transcript extends Equatable {
  const Transcript({required this.text, required this.duration});

  final String text;

  /// Length of the audio that was transcribed.
  final Duration duration;

  int get wordCount =>
      text.trim().isEmpty ? 0 : text.trim().split(RegExp(r'\s+')).length;

  @override
  List<Object?> get props => [text, duration];
}

/// Speech-to-text for a recorded answer.
abstract interface class SpeechService {
  /// Longest audio [transcribeWindow] accepts (Whisper reads 30 s at once).
  static const window = Duration(seconds: 30);

  /// [audioPath] is a WAV file, 16 kHz mono 16-bit.
  Future<Result<Transcript>> transcribe(String audioPath);

  /// One window (at most [window] long) of 16 kHz mono 16-bit PCM.
  /// Used to transcribe while the student is still speaking.
  Future<Result<String>> transcribeWindow(Uint8List pcm16kMono);
}
