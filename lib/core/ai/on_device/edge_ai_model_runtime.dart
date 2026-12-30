import 'dart:io';

import 'package:flutter/foundation.dart';
// The package has its own ModelSpec/ModelFile; ours are the app's catalog.
import 'package:flutter_edge_ai/flutter_edge_ai.dart'
    hide ModelSpec, ModelFile, ModelCatalog;
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';
import 'package:flutter_edge_ai_speech/flutter_edge_ai_speech.dart';

import '../model_catalog.dart';
import '../model_runtime.dart';

/// The only class that talks to flutter_edge_ai. Services get the loaded
/// models from here, so each model is loaded once and shared.
///
/// Follows the codelab in CLAUDE.md: engines are registered up front with
/// `FlutterEdgeAi.initialize`, models are loaded with `getActive*`.
final class EdgeAiModelRuntime implements ModelRuntime {
  /// Gemma 3 1B was converted with a 4096-token KV cache (`ekv4096`).
  static const maxTokens = 4096;

  /// Call once in `main`, before any model is used. Engines are opt-in:
  /// without them, installs work but loading fails (codelab "Troubleshooting").
  static Future<void> initializeEngines() => FlutterEdgeAi.initialize(
    inferenceEngines: const [LiteRtLmEngine()],
    sttBackends: const [LiteRtSttBackend()],
    ttsBackends: const [LiteRtTtsBackend()],
  );

  Future<InferenceModel>? _llm;
  Future<SpeechRecognizer>? _stt;
  Future<SpeechSynthesizer>? _tts;

  @override
  Future<void> register(ModelSpec spec, Map<String, String> paths) async {
    String pathOf(ModelFile f) => paths[f.fileName]!;
    switch (spec.kind) {
      case ModelKind.feedback:
        await FlutterEdgeAi.installModel(
          modelType: ModelType.gemmaIt,
          // Must be explicit: the type is not inferred from the extension.
          fileType: ModelFileType.litertlm,
        ).fromFile(pathOf(spec.files.single)).install();
      case ModelKind.speech:
        final model = spec.files.firstWhere(
          (f) => f.fileName.endsWith('.tflite'),
        );
        final tokenizer = spec.files.firstWhere(
          (f) => f.fileName.endsWith('.json'),
        );
        await FlutterEdgeAi.installStt()
            .modelFromFile(pathOf(model))
            .tokenizerFromFile(pathOf(tokenizer))
            .ofType(SttModelType.whisper)
            .install();
      case ModelKind.voice:
        // The TTS bundle is installed as one directory.
        final dir = File(pathOf(spec.files.first)).parent.path;
        await FlutterEdgeAi.installTts()
            .fromFile(dir)
            .ofType(TtsModelType.inflect)
            .install();
    }
  }

  @override
  Future<void> warmUp(ModelSpec spec) async {
    switch (spec.kind) {
      case ModelKind.feedback:
        await llm();
      case ModelKind.speech:
        await stt();
      case ModelKind.voice:
        await tts();
    }
  }

  @override
  Future<void> unloadAll() async {
    // Each uninstall closes the model built from the files first. Files
    // installed with `fromFile` are ours and stay; the repository deletes
    // them. One failing (e.g. nothing installed) must not stop the others.
    Future<void> attempt(String what, Future<void> Function() action) async {
      try {
        await action();
      } on Object catch (e) {
        debugPrint('Unload $what: $e');
      }
    }

    await attempt(
      'Gemma',
      () => FlutterEdgeAi.uninstallModel(
        ModelCatalog.feedback.files.single.fileName,
      ),
    );
    await attempt('Whisper', FlutterEdgeAi.uninstallStt);
    await attempt('voice', FlutterEdgeAi.uninstallTts);
    _llm = null;
    _stt = null;
    _tts = null;
    _sttBackend = null;
  }

  /// Gemma, loaded once. GPU first (faster), CPU if the GPU path fails.
  Future<InferenceModel> llm() => _llm ??= _loadLlm().catchError((Object e) {
    _llm = null; // allow a retry
    throw e;
  });

  /// Which backend Whisper loaded on (`gpu` / `cpu`), for speed logs.
  String get sttBackend => _sttBackend ?? 'not loaded';
  String? _sttBackend;

  /// Whisper, loaded once; output language fixed to English.
  /// GPU first: on CPU a 30 s window took ~22 s on a Motorola Edge 50 Neo.
  Future<SpeechRecognizer> stt() => _stt ??= _loadStt().catchError((Object e) {
    _stt = null;
    throw e;
  });

  Future<SpeechRecognizer> _loadStt() async {
    try {
      final recognizer = await FlutterEdgeAi.getActiveStt(
        language: 'en',
        preferredBackend: PreferredBackend.gpu,
      );
      _sttBackend = 'gpu';
      return recognizer;
    } on Object catch (e) {
      debugPrint('Whisper GPU load failed, retrying on CPU: $e');
      final recognizer = await FlutterEdgeAi.getActiveStt(
        language: 'en',
        preferredBackend: PreferredBackend.cpu,
      );
      _sttBackend = 'cpu';
      return recognizer;
    }
  }

  /// Inflect-Nano, loaded once.
  Future<SpeechSynthesizer> tts() =>
      _tts ??= FlutterEdgeAi.getActiveTts().catchError((Object e) {
        _tts = null;
        throw e;
      });

  Future<InferenceModel> _loadLlm() async {
    try {
      return await FlutterEdgeAi.getActiveModel(
        maxTokens: maxTokens,
        preferredBackend: PreferredBackend.gpu,
      );
    } on Object catch (e) {
      debugPrint('Gemma GPU load failed, retrying on CPU: $e');
      return FlutterEdgeAi.getActiveModel(
        maxTokens: maxTokens,
        preferredBackend: PreferredBackend.cpu,
      );
    }
  }
}
