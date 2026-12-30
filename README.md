# BandUp: IELTS Speaking Practice

A free, privacy-focused Flutter app for practising the IELTS Speaking test.
Take a full mock test, and on-device AI gives you feedback and an estimated band **range** (e.g. 6.0–6.5).
Your voice never leaves your phone: no cloud, no login.

> BandUp is not affiliated with or endorsed by IELTS, the British Council, IDP or Cambridge.
> Band ranges are practice estimates, not official scores.

## Features

- **Full mock Speaking test**: Part 1 interview, Part 2 cue card (1 min prep, up to 2 min talk) and Part 3 discussion, with a spoken examiner voice
- **On-device AI feedback**: strengths and things to improve, written by Gemma 3 1B
- **Band range estimate** for Fluency & Coherence, Lexical Resource, Grammar and Pronunciation
- **Retake and compare**: re-record Part 2 and compare your attempts
- **Progress tracking**: see how your estimates change over time
- **Learn and practice**: test format, tips and single-part practice
- **Private by design**: recordings and transcripts stay on the device; delete all data and models from inside the app

## How it works

| Step | Technology |
|------|------------|
| Speech to text | Whisper Base, on-device (`flutter_edge_ai_speech`) |
| Feedback | Gemma 3 1B, on-device (`flutter_edge_ai_litertlm`) |
| Examiner voice | Inflect-Nano TTS, on-device |
| Scoring | Pure Dart: speaking rate, pauses, fillers, vocabulary range and grammar signals → band range |

Band ranges are computed in Dart, not by the LLM, so the same answer always gets the same estimate.
The LLM only writes the feedback text.

The models (~700 MB) are **not bundled** in the app, which keeps the install small.
Before downloading, the app checks the device (Android version, RAM, free storage).
The download is resumable, and every file is verified with SHA-256.
Models are served from the public [`models-v1`](https://github.com/Sumit986-pixel/bandup-models/releases/tag/models-v1) GitHub release.

## Tech stack

- **Flutter / Dart 3**, pinned with [FVM](https://fvm.app) (see `.fvmrc`)
- **State management:** BLoC (`flutter_bloc`, `equatable`)
- **Navigation:** `go_router` · **DI:** `get_it`
- **Storage:** Hive CE, `shared_preferences`
- **Downloads:** `dio` (resumable, with progress) + `crypto` (SHA-256)
- **Audio:** `record` (16 kHz mono), `just_audio`
- **Monitoring:** Firebase Analytics and Crashlytics
- **Testing:** `flutter_test`, `bloc_test`, `mocktail`, integration tests for accuracy evaluation

## Architecture

Feature-first clean architecture:

```
UI → Bloc → Repository (abstract, in domain/) → data sources (local, on-device AI, download)
```

- Blocs depend only on abstract repositories and services, injected with `get_it`.
- Repositories return domain models and map errors to `Result` / `Failure`.
- AI sits behind `AiService` and `SpeechService` interfaces, so a cloud fallback can be added later without touching the blocs.
- The test logic sits behind an `ExamModule` interface. IELTS is the first module, so other speaking exams can be added later.

```
lib/
  core/          # ai, analytics, config, di, errors, legal, router, theme, utils, widgets
  exams/         # ExamModule interface + ielts/
  features/
    onboarding/  profile/  home/  device_check/  model_download/
    mock_test/   results/  feedback/  progress/  learn/  practice/  data_controls/
      <feature>/data | domain | presentation (bloc, view, widgets)
```

## Requirements

- Android 11+ (API 30) with at least 4 GB RAM
- About 1.5 GB of free storage for the models
- Wi-Fi recommended for the one-time model download

iOS support is planned.

## Run it locally

```bash
# 1. Install the pinned Flutter version and packages
fvm install
fvm flutter pub get

# 2. Firebase config is not in the repo. Connect your own Firebase project:
fvm dart pub global activate flutterfire_cli
fvm dart pub global run flutterfire_cli:flutterfire configure

# 3. Run (MODEL_URL is required; it is where the models are downloaded from)
fvm flutter run \
  --dart-define=MODEL_URL=https://github.com/Sumit986-pixel/bandup-models/releases/download/models-v1 \
  --dart-define=PRIVACY_POLICY_URL=https://bandup-privacy.vercel.app/
```

Run the tests and the analyzer:

```bash
fvm flutter test
fvm flutter analyze
```

Release builds need your own signing key in `android/key.properties`
(see [Flutter's Android deployment guide](https://docs.flutter.dev/deployment/android)). It is never committed.

## Privacy

- [Privacy policy](https://bandup-privacy.vercel.app/)
- [Terms of use](https://bandup-privacy.vercel.app/terms.html)

## Model licences

The models are used unmodified and redistributed in the
[bandup-models](https://github.com/Sumit986-pixel/bandup-models/releases/tag/models-v1) release.

- **Gemma 3 1B**: [Gemma Terms of Use](https://ai.google.dev/gemma/terms)
- **Whisper Base**: MIT licence (OpenAI)
- **Inflect-Nano**: see the model's own licence
