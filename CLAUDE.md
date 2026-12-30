# BandUp — project context for Claude Code

## Tooling: FVM
This project uses FVM. Pinned Flutter version: **3.47.1** (see `.fvmrc`).
- Always run `fvm flutter ...` / `fvm dart ...`, never bare `flutter` or `dart`.
  - e.g. `fvm flutter pub get`, `fvm flutter pub add <pkg>`, `fvm flutter analyze`, `fvm flutter test`,
    `fvm dart run build_runner build -d`, `fvm flutter run --dart-define=MODEL_URL=...`
- `.fvm/` (including the `.fvm/flutter_sdk` symlink) is gitignored; `.fvmrc` is committed.

## What we're building
BandUp ("BandUp: IELTS Speaking Practice") is a free, privacy-focused Flutter app (Android + iOS) for IELTS prep. IELTS is the first module; keep the architecture exam-agnostic so other mock interviews can be added later.

Core feature: mock Speaking test. A topic is shown, the student speaks, on-device AI evaluates and gives feedback plus a band RANGE (e.g. 6.0–6.5), never a single score.

## Hard decisions
- MVP is on-device AI only, no cloud. Keep an `AiService` abstraction so a cloud fallback can be added later (long-term: hybrid, on-device first).
- Models (downloaded at runtime, NOT bundled; keep install size small):
  - Speech-to-text: flutter_edge_ai_speech + Whisper Base (Tiny as fallback)
  - LLM feedback: Gemma 3 1B (self-hosted on GitHub Releases)
  - TTS: Inflect-Nano
  - Band ranges computed in Dart, not by the LLM
- Must run smoothly on 4–8 GB RAM phones. Android 11+.
- State management: BLoC (flutter_bloc + equatable). Not Riverpod.
- No login for MVP: local profile only. Firebase Analytics. AdMob and optional Google sign-in later.

## User flow
Onboarding / IELTS info -> Profile -> "Start mock interview" -> Device Check (device, RAM gate, storage gate, download size) -> Model download -> Mock speaking test -> Feedback.

## Design mockups
Read the mockups from `docs/mockups/` (the original claude.ai canvas needs a login, so don't use the link):
- `docs/mockups/01_welcome.png` ... `10_feedback_compare.png`: one PNG per screen at 2x (780x1688 = 390x844 logical px). Look at these for layout.
- `docs/mockups/bandup_mvp_screens.html`: all 10 screens as static HTML with exact inline CSS (sizes, spacing, colours, radii, copy). Use it for exact values.
- `docs/mockups/source/*.dc.html`: the original screen sources. `renderVals()` in each shows the other states (download finished, Part 2 "Speak now", Compare tab, Part 1 idle).
- Original canvas (login needed, humans only): https://claude.ai/artifact/B6Um3CCJonXwfCuFf4PoT9
Screens: Welcome, IELTS basics, Profile, Home, Device check, Model download, Part 1, Part 2 cue card, Results, Feedback & compare.
Style: indigo #4338CA primary, amber for estimates/fillers, light #F6F7FB app background, dark #14123A background for in-test screens; Space Grotesk headings + Inter body; designed at 390x844.

## Reference
Codelab followed for on-device setup: https://akanshajain.dev/codelabs/on-device-ai/

## Model files
### Gemma 3 1B (LLM feedback)
- Repo: `litert-community/Gemma3-1B-IT`
- File: `Gemma3-1B-IT_multi-prefill-seq_q4_ekv4096.litertlm` (584 MB)
- SHA256: `1325ae366d31950f137c9c357b9fa89448b176d76998180c08ceaca78bba98be`
- Source: copied unmodified from Hugging Face (pinned commits in `lib/core/ai/model_catalog.dart`).
- Verify the SHA256 after download; delete and retry if it does not match.

### Hosting (GitHub Releases)
- All model files are public release assets of `Sumit986-pixel/bandup-models`, release `models-v1`.
- The app downloads `MODEL_URL/<file name>`, where
  `MODEL_URL=https://github.com/Sumit986-pixel/bandup-models/releases/download/models-v1`,
  passed via `--dart-define=MODEL_URL=...` (dev and release). It is required; do not hardcode it.
- No login, token or `Authorization` header. The Hugging Face token is no longer used anywhere.
- Never change files in a published release; new model versions go to a new release (`models-v2`).

## Packages
Add with `fvm flutter pub add <name>` (or `fvm flutter pub add dev:<name>` for dev deps) so versions come from pub, not from memory. Routing uses go_router.
- Architecture: flutter_bloc, equatable, go_router, get_it
- On-device AI: flutter_edge_ai, flutter_edge_ai_litertlm, flutter_edge_ai_speech
- Recording: record (16 kHz mono), permission_handler
- Device check / download: device_info_plus, disk_space_plus, connectivity_plus, dio (resumable, with progress), crypto (SHA256), path_provider
- Storage: shared_preferences, hive_ce, hive_ce_flutter
- UI: google_fonts, flutter_svg, fl_chart, percent_indicator, smooth_page_indicator
- Analytics: firebase_core, firebase_analytics
- Dev: bloc_test, mocktail, flutter_lints, hive_ce_generator, build_runner
- Later (not in MVP): google_mobile_ads, google_sign_in

## Code patterns

### Folder structure (feature-first)
```
lib/
  core/            # di (get_it), router (go_router), theme, errors (Failure/Result)
  exams/           # ExamModule interface; ielts/ is the first module
  features/<feature>/
    data/          # data sources + repository implementations
    domain/        # models + abstract repositories/services
    presentation/
      bloc/  view/  widgets/
```
Keep it exam-agnostic: screens and blocs talk to an `ExamModule`, IELTS is just the first implementation.

```dart
abstract interface class ExamModule {
  String get id;                 // 'ielts'
  List<TestPart> get parts;      // Part 1, Part 2 cue card, ...
  BandRange score(SpeechMetrics m); // computed in Dart, not by the LLM
}
```

### BLoC state: sealed vs single class
- **Sealed class** when each situation shows a completely different screen with different data.
- **Single class + `status` enum + `copyWith`** when it is the same screen/data and only small parts change (timer, loader, label).
- Every `emit` replaces the whole state; there is no history.

```dart
// Sealed: different screens per state
sealed class DeviceCheckState extends Equatable {
  const DeviceCheckState();
  @override
  List<Object?> get props => [];
}
final class DeviceCheckChecking extends DeviceCheckState { const DeviceCheckChecking(); }
final class DeviceCheckPassed extends DeviceCheckState {
  const DeviceCheckPassed(this.info);
  final DeviceInfo info;
  @override
  List<Object?> get props => [info];
}
final class DeviceCheckFailed extends DeviceCheckState {
  const DeviceCheckFailed(this.reason, this.info);
  final String reason;
  final DeviceInfo info;
  @override
  List<Object?> get props => [reason, info];
}

// UI: exhaustive switch
switch (state) {
  DeviceCheckChecking() => const CheckingView(),
  DeviceCheckPassed(:final info) => PassedView(info),
  DeviceCheckFailed(:final reason, :final info) => FailedView(reason, info),
};
```

```dart
// Single class: same screen, small parts change
enum Part2Status { preparing, speaking, done }

final class Part2State extends Equatable {
  const Part2State({this.status = Part2Status.preparing, this.secondsLeft = 60, this.recordingPath});
  final Part2Status status;
  final int secondsLeft;
  final String? recordingPath;

  Part2State copyWith({Part2Status? status, int? secondsLeft, String? recordingPath}) => Part2State(
        status: status ?? this.status,
        secondsLeft: secondsLeft ?? this.secondsLeft,
        recordingPath: recordingPath ?? this.recordingPath,
      );

  @override
  List<Object?> get props => [status, secondsLeft, recordingPath];
}
// emit(state.copyWith(secondsLeft: state.secondsLeft - 1));
```

### Per-screen state choice
| # | Screen | State shape |
|---|--------|-------------|
| 1 | Welcome | no bloc |
| 2 | IELTS basics | single class (`currentPage`) or a Cubit |
| 3 | Profile | single + status (editing / saving / saved / error) |
| 4 | Home | sealed: Loading / Loaded(profile, lastAttempt) / Error |
| 5 | Device check | sealed: Checking / Passed(deviceInfo) / Failed(reason, deviceInfo) |
| 6 | Model download | sealed: Idle / Downloading(progress) / LoadingModel / Ready / Error |
| 7 | Part 1 | single + status (examinerSpeaking → listening → recording → processing); keeps questionIndex, transcript, recordings |
| 8 | Part 2 cue card | single + status (preparing → speaking → done) with secondsLeft |
| 9 | Results | sealed: Analyzing / Ready(bandRanges, metrics) / Error |
| 10 | Feedback & compare | single + status (selectedTab, isReRecording, newAttempt) |

Screens 7 and 8 can share one `MockTestBloc`.

### Repository pattern
`UI → Bloc → Repository (abstract, in domain/) → data sources`
- Data sources: local (Hive / shared_preferences / files), on-device AI (flutter_edge_ai), remote (dio download).
- Blocs depend only on abstract repositories/services, injected with get_it.
- Repositories return domain models, never package types, and map errors to `Result`/`Failure`.
- AI is behind interfaces with an on-device implementation; a cloud implementation can be added later without touching blocs.

```dart
// core/errors
sealed class Result<T> { const Result(); }
final class Ok<T> extends Result<T> { const Ok(this.value); final T value; }
final class Err<T> extends Result<T> { const Err(this.failure); final Failure failure; }

// domain/
abstract interface class AiService {
  Future<Result<Feedback>> evaluate(String transcript, ExamModule exam);
}
abstract interface class SpeechService {
  Future<Result<Transcript>> transcribe(String audioPath); // 16 kHz mono
}
abstract interface class ModelRepository {
  Stream<DownloadProgress> download(ModelSpec spec); // resumable
  Future<Result<void>> verify(ModelSpec spec);        // SHA256
  Future<Result<void>> load(ModelSpec spec);
}
abstract interface class ProfileRepository { Future<Result<Profile>> get(); Future<Result<void>> save(Profile p); }
abstract interface class AttemptRepository { Future<Result<List<Attempt>>> all(); Future<Result<void>> add(Attempt a); }
abstract interface class DeviceRepository { Future<Result<DeviceInfo>> check(); } // RAM, storage, OS

// data/
final class OnDeviceAiService implements AiService { /* flutter_edge_ai + Gemma 3 1B */ }
final class OnDeviceSpeechService implements SpeechService { /* flutter_edge_ai_speech + Whisper */ }

// core/di
final getIt = GetIt.instance;
void setupDi() {
  getIt
    ..registerLazySingleton<AiService>(OnDeviceAiService.new)
    ..registerLazySingleton<SpeechService>(OnDeviceSpeechService.new);
}
```
