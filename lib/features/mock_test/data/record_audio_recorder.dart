import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../../../core/ai/wav.dart';
import '../domain/audio_recorder_service.dart';
import '../domain/recording_store.dart';

/// `record` package in stream mode: raw 16 kHz mono PCM goes to the caller
/// as it is recorded (for live transcription) and is also kept, then saved
/// as a WAV in the app's temp folder on stop. Audio never leaves the phone.
final class RecordAudioRecorder implements AudioRecorderService {
  RecordAudioRecorder(this._store);

  final RecordingStore _store;
  final _recorder = AudioRecorder();

  static const sampleRate = 16000;

  /// Whisper's input format.
  static const config = RecordConfig(
    encoder: AudioEncoder.pcm16bits,
    sampleRate: sampleRate,
    numChannels: 1,
    // Phones' speech processing helps Whisper in noisy rooms.
    noiseSuppress: true,
    autoGain: true,
  );

  BytesBuilder? _recorded;
  StreamController<Uint8List>? _out;
  StreamSubscription<Uint8List>? _in;

  @override
  Future<MicPermission> requestPermission() async {
    final status = await Permission.microphone.request();
    if (status.isGranted || status.isLimited) return MicPermission.granted;
    if (status.isPermanentlyDenied || status.isRestricted) {
      return MicPermission.permanentlyDenied;
    }
    return MicPermission.denied;
  }

  @override
  Future<void> openSettings() => openAppSettings();

  @override
  Future<Stream<Uint8List>> start() async {
    await _closeStreams();
    final recorded = _recorded = BytesBuilder(copy: false);
    final out = _out = StreamController<Uint8List>();
    final pcm = await _recorder.startStream(config);
    _in = pcm.listen(
      (chunk) {
        recorded.add(chunk);
        out.add(chunk);
      },
      onError: out.addError,
      onDone: out.close,
    );
    return out.stream;
  }

  @override
  Future<String?> stop() async {
    final recorded = _recorded;
    if (recorded == null) return null;
    await _recorder.stop();
    // Let the last chunks arrive, then close the stream for the listener.
    await _in?.asFuture<void>().timeout(
      const Duration(seconds: 2),
      onTimeout: () {},
    );
    await _closeStreams();
    _recorded = null;

    final dir = Directory(await _store.directory());
    await dir.create(recursive: true);
    final file = File(
      '${dir.path}/${DateTime.now().millisecondsSinceEpoch}.wav',
    );
    await file.writeAsBytes(
      Wav.encode(recorded.takeBytes(), sampleRate: sampleRate),
      flush: true,
    );
    return file.path;
  }

  @override
  Stream<double> levels() => _recorder
      .onAmplitudeChanged(const Duration(milliseconds: 100))
      // dBFS: about -60 (quiet room) to 0 (clipping) -> 0..1.
      .map((a) => ((a.current + 60) / 60).clamp(0.0, 1.0));

  Future<void> _closeStreams() async {
    await _in?.cancel();
    _in = null;
    final out = _out;
    _out = null;
    if (out != null && !out.isClosed) await out.close();
  }

  @override
  Future<void> dispose() async {
    await _closeStreams();
    await _recorder.dispose();
  }
}
