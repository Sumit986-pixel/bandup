import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:band_up/core/ai/speech_service.dart';
import 'package:band_up/core/ai/voice_service.dart';
import 'package:band_up/core/errors/failure.dart';
import 'package:band_up/core/errors/result.dart';
import 'package:band_up/exams/exam_module.dart';
import 'package:band_up/features/mock_test/domain/audio_player_service.dart';
import 'package:band_up/features/mock_test/domain/audio_recorder_service.dart';
import 'package:band_up/features/mock_test/domain/mock_test_session.dart';
import 'package:band_up/features/mock_test/presentation/bloc/mock_test_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockPlayer extends Mock implements AudioPlayerService {}

class _MockVoice extends Mock implements VoiceService {}

const _card = CueCard(
  topic: 'Describe a book you enjoyed reading.',
  prompts: ['what the book was'],
  closing: 'and explain why you enjoyed it.',
);

/// Two Part 1 questions keep the tests short.
class _FakeExam implements ExamModule {
  @override
  String get id => 'ielts';

  @override
  MockTestScript createScript(Random random) =>
      const MockTestScript(interviewQuestions: ['Q1?', 'Q2?'], cueCard: _card);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A microphone the test "speaks" into: [speak] pushes PCM seconds.
class _FakeRecorder implements AudioRecorderService {
  MicPermission permission = MicPermission.granted;
  StreamController<Uint8List>? _mic;
  final levelsCtrl = StreamController<double>.broadcast();
  int files = 0;
  bool disposed = false;
  bool settingsOpened = false;

  bool get isRecording => _mic != null;

  /// Pushes [seconds] of loud audio (silence would be shortened before
  /// Whisper, see SilenceCompactor).
  void speak(double seconds) {
    final samples = (16000 * seconds).round();
    final d = ByteData(samples * 2);
    for (var i = 0; i < samples; i++) {
      d.setInt16(i * 2, (i ~/ 20).isEven ? 3000 : -3000, Endian.little);
    }
    _mic!.add(d.buffer.asUint8List());
  }

  @override
  Future<MicPermission> requestPermission() async => permission;

  @override
  Future<void> openSettings() async => settingsOpened = true;

  @override
  Future<Stream<Uint8List>> start() async =>
      (_mic = StreamController<Uint8List>()).stream;

  @override
  Future<String?> stop() async {
    final mic = _mic;
    if (mic == null) return null;
    _mic = null;
    await mic.close();
    return 'answer${files++}.wav';
  }

  @override
  Stream<double> levels() => levelsCtrl.stream;

  @override
  Future<void> dispose() async => disposed = true;
}

/// Whisper stand-in: `"<n>s"` per window; optionally gated or failing.
class _FakeSpeech implements SpeechService {
  final windows = <int>[];
  Completer<void>? gate;
  bool fail = false;

  @override
  Future<Result<String>> transcribeWindow(Uint8List pcm) async {
    final seconds = pcm.length ~/ (16000 * 2);
    windows.add(seconds);
    await gate?.future;
    return fail ? const Err(AiFailure('whisper failed')) : Ok('${seconds}s');
  }

  @override
  Future<Result<Transcript>> transcribe(String audioPath) =>
      throw UnimplementedError();
}

void main() {
  late _FakeRecorder recorder;
  late _MockPlayer player;
  late _FakeSpeech speech;
  late _MockVoice voice;
  late StreamController<void> ticks;
  late MockTestBloc bloc;

  setUpAll(() => registerFallbackValue(Uint8List(0)));

  setUp(() {
    recorder = _FakeRecorder();
    player = _MockPlayer();
    speech = _FakeSpeech();
    voice = _MockVoice();
    ticks = StreamController<void>.broadcast();

    when(() => voice.speak(any()))
        .thenAnswer((_) async => Ok(Uint8List.fromList([1, 2, 3])));
    when(() => player.playWav(any())).thenAnswer((_) async {});
    when(() => player.stop()).thenAnswer((_) async {});
    when(() => player.dispose()).thenAnswer((_) async {});

    bloc = MockTestBloc(
      exam: _FakeExam(),
      recorder: recorder,
      player: player,
      speech: speech,
      voice: voice,
      ticker: () => ticks.stream,
    );
  });

  tearDown(() async {
    await bloc.close();
    await ticks.close();
  });

  Future<MockTestState> until(bool Function(MockTestState) test) =>
      test(bloc.state)
      ? Future.value(bloc.state)
      : bloc.stream.firstWhere(test).timeout(const Duration(seconds: 2));

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 5));

  Future<void> tick(int n) async {
    for (var i = 0; i < n; i++) {
      ticks.add(null);
      await Future<void>.delayed(Duration.zero);
    }
  }

  /// Records an answer of [seconds] to the current Part 1 question.
  Future<void> answer(double seconds) async {
    bloc.add(const MockTestMicPressed());
    await until((s) => s.interviewStatus == InterviewStatus.recording);
    recorder.speak(seconds);
    bloc.add(const MockTestMicPressed());
    await until((s) => s.interviewStatus == InterviewStatus.answered);
  }

  Future<void> goToPart2() async {
    bloc
      ..add(const MockTestNextPressed())
      ..add(const MockTestNextPressed());
    await until((s) => s.stage == MockTestStage.longTurn);
  }

  test('starts on Part 1, question 1, examiner speaking', () {
    expect(bloc.state.stage, MockTestStage.interview);
    expect(bloc.state.currentQuestion, 'Q1?');
    expect(bloc.state.interviewStatus, InterviewStatus.examinerSpeaking);
  });

  test('the examiner reads the question, then waits for an answer', () async {
    bloc.add(const MockTestStarted());
    await until((s) => s.interviewStatus == InterviewStatus.waitingForAnswer);
    verify(() => voice.speak('Q1?')).called(1);
    verify(() => player.playWav(any())).called(1);
  });

  test('if the voice fails the test still goes on (text is shown)', () async {
    when(() => voice.speak(any()))
        .thenAnswer((_) async => const Err(AiFailure('tts')));
    bloc.add(const MockTestStarted());
    await until((s) => s.interviewStatus == InterviewStatus.waitingForAnswer);
    verifyNever(() => player.playWav(any()));
  });

  group('Part 1', () {
    test('stop -> answered at once; transcript arrives after', () async {
      speech.gate = Completer<void>(); // Whisper "slow"
      await answer(5);

      expect(bloc.state.interviewStatus, InterviewStatus.answered);
      expect(bloc.state.isTranscribingCurrent, isTrue);
      expect(bloc.state.currentAnswer, isNull);

      speech.gate!.complete();
      final s = await until((s) => s.currentAnswer != null);
      expect(s.currentAnswer!.transcript.text, '5s');
      expect(s.isTranscribingCurrent, isFalse);
    });

    test(
      'next works while the previous answer is still transcribing',
      () async {
        speech.gate = Completer<void>();
        await answer(5);

        bloc.add(const MockTestNextPressed());
        final s = await until((s) => s.questionIndex == 1);
        expect(s.transcribing, contains('Q1?'));
      },
    );

    test('a 50 s answer is transcribed in windows while speaking', () async {
      final w = MockTestBloc.liveWindow.inSeconds; // 30
      bloc.add(const MockTestMicPressed());
      await until((s) => s.interviewStatus == InterviewStatus.recording);
      recorder.speak(w.toDouble());
      await settle();
      expect(speech.windows, [w]); // before the student stopped

      recorder.speak(50.0 - w);
      bloc.add(const MockTestMicPressed());
      final s = await until((s) => s.currentAnswer != null);
      expect(speech.windows, [w, 50 - w]);
      expect(s.currentAnswer!.transcript.text, '${w}s ${50 - w}s');
    });

    test('re-recording replaces the earlier answer', () async {
      await answer(5);
      await until((s) => s.currentAnswer != null);
      await answer(8);
      final s = await until((s) => s.currentAnswer?.transcript.text == '8s');

      expect(s.answers, hasLength(1));
      expect(s.currentAnswer!.audioPath, 'answer1.wav');
    });

    test('pressing the mic while the examiner talks stops the voice', () async {
      final playing = Completer<void>();
      when(() => player.playWav(any())).thenAnswer((_) => playing.future);
      bloc.add(const MockTestStarted());
      await until((s) => s.interviewStatus == InterviewStatus.examinerSpeaking);

      bloc.add(const MockTestMicPressed());
      await until((s) => s.interviewStatus == InterviewStatus.recording);
      playing.complete();
      await settle();

      verify(() => player.stop()).called(greaterThanOrEqualTo(1));
      expect(bloc.state.interviewStatus, InterviewStatus.recording);
    });

    test('mic denied: message, no recording', () async {
      recorder.permission = MicPermission.denied;
      bloc.add(const MockTestMicPressed());
      await until((s) => s.errorMessage != null);

      expect(bloc.state.interviewStatus, isNot(InterviewStatus.recording));
      expect(bloc.state.micBlocked, isFalse);
      expect(recorder.isRecording, isFalse);
    });

    test('mic permanently denied: offers settings', () async {
      recorder.permission = MicPermission.permanentlyDenied;
      bloc.add(const MockTestMicPressed());
      await until((s) => s.micBlocked);

      bloc.add(const MockTestOpenSettingsPressed());
      await settle();
      expect(recorder.settingsOpened, isTrue);
    });

    test('transcription failure: answer kept (empty) with a message', () async {
      speech.fail = true;
      await answer(5);

      final s = await until((s) => s.currentAnswer != null);
      expect(s.currentAnswer!.transcript.text, '');
      expect(s.errorMessage, 'whisper failed');
    });

    test('a Part 1 answer stops by itself after 60 s', () async {
      bloc.add(const MockTestMicPressed());
      await until((s) => s.interviewStatus == InterviewStatus.recording);

      await tick(MockTestBloc.maxInterviewAnswerSeconds);

      await until((s) => s.interviewStatus == InterviewStatus.answered);
    });

    test(
      'next after the last question opens Part 2 with 60 s to prepare',
      () async {
        bloc.add(const MockTestStarted());
        await until(
          (s) => s.interviewStatus == InterviewStatus.waitingForAnswer,
        );
        await goToPart2();

        expect(bloc.state.longTurnStatus, LongTurnStatus.preparing);
        expect(bloc.state.secondsLeft, MockTestBloc.prepSeconds);
        verify(() => voice.speak(_card.topic)).called(1);
      },
    );
  });

  group('Part 2', () {
    test('prep timer counts down, then speaking starts by itself', () async {
      await goToPart2();
      await tick(3);
      expect(bloc.state.secondsLeft, MockTestBloc.prepSeconds - 3);

      await tick(MockTestBloc.prepSeconds - 3);

      final s = await until((s) => s.longTurnStatus == LongTurnStatus.speaking);
      expect(s.secondsLeft, MockTestBloc.longTurnSeconds);
      expect(recorder.isRecording, isTrue);
    });

    test('2-minute answer: windows start while speaking, Finish waits for '
        'just the last one', () async {
      final w = MockTestBloc.liveWindow.inSeconds;
      final count = 120 ~/ w; // 8 windows of 15 s
      await goToPart2();
      bloc.add(const MockTestSpeakingStarted());
      await until((s) => s.longTurnStatus == LongTurnStatus.speaking);

      for (var i = 0; i < 4; i++) {
        recorder.speak(30);
        await settle();
      }
      // Every window was full during speech, so Whisper started them all.
      expect(speech.windows, List.filled(count, w));

      bloc.add(const MockTestFinishPressed());
      final s = await until((s) => s.stage == MockTestStage.finished);
      expect(
        s.session!.answers.single.transcript.text,
        List.filled(count, '${w}s').join(' '),
      );
      expect(
        s.session!.answers.single.transcript.duration,
        const Duration(minutes: 2),
      );
    });

    test('finish waits for Part 1 transcripts still running', () async {
      speech.gate = Completer<void>();
      await answer(5); // Part 1 answer stuck in Whisper
      await goToPart2();
      bloc.add(const MockTestSpeakingStarted());
      await until((s) => s.longTurnStatus == LongTurnStatus.speaking);
      recorder.speak(10);
      bloc.add(const MockTestFinishPressed());
      await until((s) => s.longTurnStatus == LongTurnStatus.processing);
      await settle();
      expect(bloc.state.stage, isNot(MockTestStage.finished));

      speech.gate!.complete();
      final s = await until((s) => s.stage == MockTestStage.finished);
      expect(s.session!.answers.map((a) => a.part), [
        TestPartKind.interview,
        TestPartKind.longTurn,
      ]);
    });

    test('notes travel to Results with the session', () async {
      await goToPart2();
      bloc.add(const MockTestNotesChanged('Atomic Habits · 2nd year'));
      bloc.add(const MockTestSpeakingStarted());
      await until((s) => s.longTurnStatus == LongTurnStatus.speaking);
      recorder.speak(5);
      bloc.add(const MockTestFinishPressed());

      final s = await until((s) => s.stage == MockTestStage.finished);
      expect(s.session!.notes, 'Atomic Habits · 2nd year');
      expect(s.session!.answers.single.question, _card.topic);
    });

    test('speaking time runs out: finishes by itself', () async {
      await goToPart2();
      bloc.add(const MockTestSpeakingStarted());
      await until((s) => s.longTurnStatus == LongTurnStatus.speaking);
      recorder.speak(5);

      await tick(MockTestBloc.longTurnSeconds);

      await until((s) => s.stage == MockTestStage.finished);
    });

    test('waveform keeps only the latest 24 levels', () async {
      await goToPart2();
      bloc.add(const MockTestSpeakingStarted());
      await until((s) => s.longTurnStatus == LongTurnStatus.speaking);

      for (var i = 0; i < 30; i++) {
        recorder.levelsCtrl.add(i / 30);
      }
      await until((s) => s.levels.length == 24 && s.levels.last == 29 / 30);
    });
  });

  test('closing the test releases the mic and the player', () async {
    await bloc.close();
    expect(recorder.disposed, isTrue);
    verify(() => player.dispose()).called(1);
  });

  test(
    're-record: straight to Part 2 with the same card, Part 2 only',
    () async {
      const other = CueCard(
        topic: 'Describe a place you visited.',
        prompts: ['where'],
        closing: 'and explain why.',
      );
      final retake = MockTestBloc(
        exam: _FakeExam(),
        recorder: _FakeRecorder(),
        player: player,
        speech: speech,
        voice: voice,
        ticker: () => ticks.stream,
        request: const TestRequest(TestScope.longTurn, cueCard: other),
      );
      addTearDown(retake.close);
      expect(retake.state.stage, MockTestStage.longTurn);
      expect(retake.state.script.cueCard, other);

      // The state already shows the prep screen, so Started emits nothing new.
      retake.add(const MockTestStarted());
      await settle();
      verify(() => voice.speak(other.topic)).called(1);

      retake.add(const MockTestSpeakingStarted());
      await retake.stream.firstWhere(
        (s) => s.longTurnStatus == LongTurnStatus.speaking,
      );
      retake.add(const MockTestFinishPressed());
      final done = await retake.stream.firstWhere(
        (s) => s.stage == MockTestStage.finished,
      );
      expect(done.session!.scope, TestScope.longTurn);
      expect(done.session!.answers.single.part, TestPartKind.longTurn);
    },
  );

  group('Part 3 and one-part practice', () {
    MockTestBloc build(TestRequest request) {
      final b = MockTestBloc(
        exam: _FakeExamWithPart3(),
        recorder: recorder,
        player: player,
        speech: speech,
        voice: voice,
        ticker: () => ticks.stream,
        request: request,
      );
      addTearDown(b.close);
      return b;
    }

    Future<MockTestState> waitFor(
      MockTestBloc b,
      bool Function(MockTestState) test,
    ) => test(b.state)
        ? Future.value(b.state)
        : b.stream.firstWhere(test).timeout(const Duration(seconds: 2));

    Future<void> answerOn(MockTestBloc b, double seconds) async {
      b.add(const MockTestMicPressed());
      await waitFor(b, (s) => s.interviewStatus == InterviewStatus.recording);
      recorder.speak(seconds);
      b.add(const MockTestMicPressed());
      await waitFor(b, (s) => s.interviewStatus == InterviewStatus.answered);
    }

    test('full mock: Part 2 Finish leads to Part 3, then Results', () async {
      final b = build(TestRequest.fullMock);
      b
        ..add(const MockTestNextPressed())
        ..add(const MockTestNextPressed());
      await waitFor(b, (s) => s.stage == MockTestStage.longTurn);
      expect(b.state.nextStage, MockTestStage.discussion);

      b.add(const MockTestSpeakingStarted());
      await waitFor(b, (s) => s.longTurnStatus == LongTurnStatus.speaking);
      recorder.speak(5);
      b.add(const MockTestFinishPressed());
      final p3 = await waitFor(b, (s) => s.stage == MockTestStage.discussion);
      expect(p3.currentQuestion, 'D1?');
      expect(p3.questionIndex, 0);

      await answerOn(b, 4);
      b.add(const MockTestNextPressed());
      await waitFor(b, (s) => s.questionIndex == 1);
      b.add(const MockTestNextPressed()); // last Part 3 question
      final done = await waitFor(b, (s) => s.stage == MockTestStage.finished);

      expect(done.session!.scope, TestScope.full);
      expect(done.session!.answers.map((a) => a.part), [
        TestPartKind.longTurn,
        TestPartKind.discussion,
      ]);
      expect(done.session!.answers.last.question, 'D1?');
    });

    test('Part 1 practice ends after Part 1', () async {
      final b = build(const TestRequest(TestScope.interview));
      await answerOn(b, 3);
      expect(b.state.nextStage, MockTestStage.finished);
      b
        ..add(const MockTestNextPressed())
        ..add(const MockTestNextPressed());
      final done = await waitFor(b, (s) => s.stage == MockTestStage.finished);
      expect(done.session!.scope, TestScope.interview);
      expect(done.session!.answers.single.part, TestPartKind.interview);
    });

    test('Part 3 practice starts on the discussion questions', () async {
      final b = build(const TestRequest(TestScope.discussion));
      expect(b.state.stage, MockTestStage.discussion);
      b.add(const MockTestStarted());
      await waitFor(
        b,
        (s) => s.interviewStatus == InterviewStatus.waitingForAnswer,
      );
      verify(() => voice.speak('D1?')).called(1);
    });
  });
}

/// Like [_FakeExam] but with two Part 3 questions.
class _FakeExamWithPart3 extends _FakeExam {
  @override
  MockTestScript createScript(Random random) => const MockTestScript(
    interviewQuestions: ['Q1?', 'Q2?'],
    cueCard: _card,
    discussionQuestions: ['D1?', 'D2?'],
  );
}
