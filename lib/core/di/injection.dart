import 'dart:io';

import 'package:dio/dio.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:get_it/get_it.dart';
import 'package:hive_ce_flutter/hive_ce_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../exams/exam_module.dart';
import '../../exams/ielts/ielts_module.dart';
import '../../features/device_check/data/device_repository_impl.dart';
import '../../features/model_download/data/model_repository_impl.dart';
import '../../features/model_download/domain/model_repository.dart';
import '../../features/mock_test/data/just_audio_player.dart';
import '../../features/mock_test/data/record_audio_recorder.dart';
import '../../features/mock_test/data/temp_recording_store.dart';
import '../../features/mock_test/domain/recording_store.dart';
import '../../features/mock_test/domain/audio_player_service.dart';
import '../../features/mock_test/domain/audio_recorder_service.dart';
import '../../features/device_check/domain/device_repository.dart';
import '../../features/profile/data/profile_repository_impl.dart';
import '../../features/profile/domain/profile_repository.dart';
import '../../features/results/data/attempt_repository_impl.dart';
import '../../features/results/data/wav_pause_counter.dart';
import '../../features/results/domain/attempt_repository.dart';
import '../../features/results/domain/pause_counter.dart';
import '../ai/ai_service.dart';
import '../ai/model_runtime.dart';
import '../ai/on_device/edge_ai_model_runtime.dart';
import '../ai/on_device/on_device_ai_service.dart';
import '../ai/on_device/on_device_speech_service.dart';
import '../ai/on_device/on_device_voice_service.dart';
import '../ai/speech_service.dart';
import '../ai/voice_service.dart';
import '../analytics/analytics_service.dart';

final getIt = GetIt.instance;

/// Registers repositories and services. Blocs are created per screen and
/// receive their dependencies from here. Call after `Firebase.initializeApp`.
Future<void> setupDi() async {
  await Hive.initFlutter();
  final attemptsBox = await Hive.openBox<Map<dynamic, dynamic>>(
    AttemptRepositoryImpl.boxName,
  );

  getIt
    // IELTS is the only exam for now; screens read it through ExamModule.
    ..registerSingleton<ExamModule>(const IeltsModule())
    ..registerLazySingleton<AnalyticsService>(
      () => FirebaseAnalyticsService(FirebaseAnalytics.instance),
    )
    ..registerLazySingleton<DeviceRepository>(DeviceRepositoryImpl.new)
    ..registerLazySingleton<ProfileRepository>(
      () => ProfileRepositoryImpl(SharedPreferencesAsync()),
    )
    ..registerLazySingleton<AttemptRepository>(
      () => AttemptRepositoryImpl(attemptsBox),
    )
    ..registerLazySingleton<PauseCounter>(() => const WavPauseCounter())
    // On-device AI: one runtime owns the loaded models; services share it.
    ..registerLazySingleton<EdgeAiModelRuntime>(EdgeAiModelRuntime.new)
    ..registerLazySingleton<ModelRuntime>(() => getIt<EdgeAiModelRuntime>())
    ..registerLazySingleton<AiService>(
      () => OnDeviceAiService(getIt<EdgeAiModelRuntime>()),
    )
    ..registerLazySingleton<SpeechService>(
      () => OnDeviceSpeechService(getIt<EdgeAiModelRuntime>()),
    )
    ..registerLazySingleton<VoiceService>(
      () => OnDeviceVoiceService(getIt<EdgeAiModelRuntime>()),
    )
    // A fresh recorder + player per test; the MockTestBloc disposes them.
    ..registerLazySingleton<RecordingStore>(() => const TempRecordingStore())
    ..registerFactory<AudioRecorderService>(
      () => RecordAudioRecorder(getIt<RecordingStore>()),
    )
    ..registerFactory<AudioPlayerService>(JustAudioPlayer.new)
    ..registerLazySingleton<ModelRepository>(
      () => ModelRepositoryImpl(
        dio: Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 20),
            // Time between bytes, not the whole download.
            receiveTimeout: const Duration(seconds: 60),
          ),
        ),
        runtime: getIt<ModelRuntime>(),
        modelsRoot: _modelsRoot,
      ),
    );
}

/// `<app support>/models/v1`: private to the app, not in the cache (the OS
/// may clear the cache). `v1` matches the `models-v1` GitHub release.
Future<Directory> _modelsRoot() async {
  final support = await getApplicationSupportDirectory();
  return Directory('${support.path}/models/v1');
}
