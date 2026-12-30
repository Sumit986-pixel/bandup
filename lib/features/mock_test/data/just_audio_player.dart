import 'dart:io';
import 'dart:typed_data';

import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/audio_player_service.dart';

/// just_audio, playing the TTS WAV from a temp file (works on Android + iOS).
final class JustAudioPlayer implements AudioPlayerService {
  final _player = AudioPlayer();

  @override
  Future<void> playWav(Uint8List wav) async {
    final file = File('${(await getTemporaryDirectory()).path}/examiner.wav');
    await file.writeAsBytes(wav, flush: true);
    await playFile(file.path);
  }

  @override
  Future<void> playFile(String path) async {
    await _player.setFilePath(path);
    // play() completes when playback finishes, is paused or stopped.
    await _player.play();
  }

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> dispose() => _player.dispose();
}
