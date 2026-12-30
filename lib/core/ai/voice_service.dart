import 'dart:typed_data';

import '../errors/result.dart';

/// Text-to-speech for the examiner's questions.
abstract interface class VoiceService {
  /// The spoken [text] as a complete WAV file (mono, 16-bit), ready for any
  /// audio player.
  Future<Result<Uint8List>> speak(String text);
}
