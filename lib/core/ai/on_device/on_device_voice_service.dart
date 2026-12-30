import 'dart:typed_data';

import '../../errors/failure.dart';
import '../../errors/result.dart';
import '../voice_service.dart';
import '../wav.dart';
import 'edge_ai_model_runtime.dart';

/// Inflect-Nano examiner voice (English-only, the fastest TTS in the package).
final class OnDeviceVoiceService implements VoiceService {
  OnDeviceVoiceService(this._runtime);

  final EdgeAiModelRuntime _runtime;

  @override
  Future<Result<Uint8List>> speak(String text) async {
    if (text.trim().isEmpty) return Ok(Uint8List(0));
    try {
      final synth = await _runtime.tts();
      final pcm = await synth.synthesize(text);
      return Ok(Wav.encode(pcm, sampleRate: synth.sampleRate));
    } on Object catch (e) {
      return Err(AiFailure('Could not play the examiner voice: $e'));
    }
  }
}
