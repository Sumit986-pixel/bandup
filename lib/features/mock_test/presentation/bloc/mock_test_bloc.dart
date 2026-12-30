import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/ai/incremental_transcriber.dart';
import '../../../../core/ai/speech_service.dart';
import '../../../../core/ai/voice_service.dart';
import '../../../../core/errors/result.dart';
import '../../../../exams/exam_module.dart';
import '../../domain/audio_player_service.dart';
import '../../domain/audio_recorder_service.dart';
import '../../domain/mock_test_session.dart';

part 'mock_test_event.dart';
part 'mock_test_state.dart';

/// Runs Part 1 (interview), Part 2 (cue card) and Part 3 (discussion), or a
/// single part as practice ([TestRequest]). Everything stays on the phone:
/// TTS asks, the recorder streams PCM, Whisper transcribes.
///
/// Speed: answers are transcribed while they are being spoken (30 s windows,
/// [IncrementalTranscriber]) and Part 1 never waits for Whisper; the test
/// moves on and transcripts land in the background. Only "Finish" waits, and
/// only for what is still running.
class MockTestBloc extends Bloc<MockTestEvent, MockTestState> {
  MockTestBloc({
    required ExamModule exam,
    required this._recorder,
    required this._player,
    required this._speech,
    required this._voice,
    Random? random,
    Stream<void> Function()? ticker,
    TestRequest request = TestRequest.fullMock,
  }) : _examId = exam.id,
       _ticker = ticker ?? _everySecond,
       super(_initialState(exam.createScript(random ?? Random()), request)) {
    on<MockTestStarted>(
      (e, emit) => state.stage == MockTestStage.longTurn
          ? _startLongTurn(emit)
          : _ask(emit),
    );
    on<MockTestRepeatPressed>((e, emit) => _ask(emit));
    on<MockTestMicPressed>(_onMicPressed);
    on<MockTestNextPressed>(_onNextPressed);
    on<MockTestQuestionTextToggled>(
      (e, emit) =>
          emit(state.copyWith(showQuestionText: !state.showQuestionText)),
    );
    on<MockTestNotesChanged>((e, emit) => emit(state.copyWith(notes: e.notes)));
    on<MockTestSpeakingStarted>(_onSpeakingStarted);
    on<MockTestFinishPressed>(_onFinishPressed);
    on<MockTestOpenSettingsPressed>((e, emit) => _recorder.openSettings());
    on<_Ticked>(_onTicked);
    on<_LevelChanged>(_onLevelChanged);
    on<_AnswerTranscribed>(_onAnswerTranscribed);
  }

  static const prepSeconds = 60;
  static const longTurnSeconds = 120;

  /// Part 1 answers are short; stop automatically after this.
  static const maxInterviewAnswerSeconds = 60;

  static const _waveformLength = 24;

  /// Live-transcription window: Whisper's native 30 s.
  ///
  /// Measured on a Motorola Edge 50 Neo (GPU), 2-min Part 2 answer:
  /// - 30 s: wait after Finish ~15 s, ~58 s Whisper work in total.
  /// - 15 s: wait ~7 s, but ~71 s of work, twice the cut points (words can
  ///   be garbled at a cut, which skews band scoring) and more GPU stalls.
  /// Accuracy and low-end phones matter more than 8 s, so 30 s it is.
  static const liveWindow = SpeechService.window;

  final String _examId;
  final AudioRecorderService _recorder;
  final AudioPlayerService _player;
  final SpeechService _speech;
  final VoiceService _voice;
  final Stream<void> Function() _ticker;

  StreamSubscription<void>? _ticks;
  StreamSubscription<double>? _levelSub;

  // The answer being recorded right now.
  IncrementalTranscriber? _live;
  StreamSubscription<Uint8List>? _pcmSub;
  Completer<void>? _pcmDone;

  /// Transcription jobs by answer key; the newest recording of a question
  /// replaces an older one (re-record).
  final _jobs = <String, ({int id, Future<_Transcribed> result})>{};
  int _nextJobId = 0;

  /// First stage of the requested scope. A given cue card (re-record)
  /// replaces the random one; it is only used for Part 2 practice.
  static MockTestState _initialState(
    MockTestScript picked,
    TestRequest request,
  ) {
    final script = request.cueCard == null
        ? picked
        : MockTestScript(
            interviewQuestions: picked.interviewQuestions,
            cueCard: request.cueCard!,
          );
    return switch (request.scope) {
      TestScope.full || TestScope.interview => MockTestState(
        script: script,
        scope: request.scope,
      ),
      TestScope.longTurn => MockTestState(
        script: script,
        scope: request.scope,
        stage: MockTestStage.longTurn,
        secondsLeft: prepSeconds,
      ),
      TestScope.discussion => MockTestState(
        script: script,
        scope: request.scope,
        stage: MockTestStage.discussion,
      ),
    };
  }

  static Stream<void> _everySecond() =>
      Stream<void>.periodic(const Duration(seconds: 1));

  static String _key(TestPartKind part, String question) =>
      '${part.name}|$question';

  // ---------------------------------------------------------------- Part 1

  /// The examiner (TTS) reads the current question, then waits for the
  /// student. If the voice fails, the question text is still on screen.
  Future<void> _ask(Emitter<MockTestState> emit) async {
    if (!state.stage.isQuestions || state.isRecording) return;
    final stage = state.stage;
    final index = state.questionIndex;
    emit(
      state.copyWith(
        interviewStatus: InterviewStatus.examinerSpeaking,
        errorMessage: () => null,
      ),
    );
    await _say(state.currentQuestion);
    // The student may have started answering (or moved on) meanwhile.
    if (state.stage == stage &&
        state.questionIndex == index &&
        state.interviewStatus == InterviewStatus.examinerSpeaking) {
      emit(
        state.copyWith(
          interviewStatus: state.hasAnswered(state.currentQuestion)
              ? InterviewStatus.answered
              : InterviewStatus.waitingForAnswer,
        ),
      );
    }
  }

  Future<void> _onMicPressed(
    MockTestMicPressed event,
    Emitter<MockTestState> emit,
  ) async {
    if (!state.stage.isQuestions || state.finishing) return;
    if (state.interviewStatus == InterviewStatus.recording) {
      await _stopAnswer(state.questionPart, state.currentQuestion, emit);
      emit(state.copyWith(interviewStatus: InterviewStatus.answered));
      return;
    }
    await _player.stop(); // answering interrupts the examiner
    if (!await _startRecording(emit)) return;
    emit(
      state.copyWith(
        interviewStatus: InterviewStatus.recording,
        recordingSeconds: 0,
      ),
    );
  }

  Future<void> _onNextPressed(
    MockTestNextPressed event,
    Emitter<MockTestState> emit,
  ) async {
    if (!state.stage.isQuestions || state.finishing) return;
    if (state.interviewStatus == InterviewStatus.recording) {
      await _stopAnswer(state.questionPart, state.currentQuestion, emit);
    }
    await _player.stop();

    if (state.questionIndex + 1 < state.questionCount) {
      emit(
        state.copyWith(
          questionIndex: state.questionIndex + 1,
          showQuestionText: true,
          errorMessage: () => null,
        ),
      );
      await _ask(emit);
    } else {
      await _advance(emit);
    }
  }

  /// On to the next part of this scope, or to Results.
  Future<void> _advance(Emitter<MockTestState> emit) async {
    switch (state.nextStage) {
      case MockTestStage.longTurn:
        await _startLongTurn(emit);
      case final next when next.isQuestions:
        emit(
          state.copyWith(
            stage: next,
            questionIndex: 0,
            interviewStatus: InterviewStatus.examinerSpeaking,
            showQuestionText: true,
            levels: const [],
            errorMessage: () => null,
          ),
        );
        await _ask(emit);
      default:
        await _finish(emit);
    }
  }

  // ---------------------------------------------------------------- Part 2

  Future<void> _startLongTurn(Emitter<MockTestState> emit) async {
    emit(
      state.copyWith(
        stage: MockTestStage.longTurn,
        longTurnStatus: LongTurnStatus.preparing,
        secondsLeft: prepSeconds,
        errorMessage: () => null,
      ),
    );
    _startTicking();
    // Read the topic aloud without holding up the prep timer.
    unawaited(_say(state.script.cueCard.topic));
  }

  Future<void> _onSpeakingStarted(
    MockTestSpeakingStarted event,
    Emitter<MockTestState> emit,
  ) async {
    if (state.stage != MockTestStage.longTurn ||
        state.longTurnStatus != LongTurnStatus.preparing) {
      return;
    }
    await _player.stop();
    if (!await _startRecording(emit)) return; // stays on the prep screen
    emit(
      state.copyWith(
        longTurnStatus: LongTurnStatus.speaking,
        secondsLeft: longTurnSeconds,
        levels: const [],
      ),
    );
    _startTicking();
  }

  Future<void> _onFinishPressed(
    MockTestFinishPressed event,
    Emitter<MockTestState> emit,
  ) async {
    if (state.stage != MockTestStage.longTurn ||
        state.longTurnStatus != LongTurnStatus.speaking) {
      return;
    }
    _stopTicking();
    emit(state.copyWith(longTurnStatus: LongTurnStatus.processing));
    await _stopAnswer(TestPartKind.longTurn, state.script.cueCard.topic, emit);
    await _advance(emit);
  }

  /// Waits for transcripts still running, then hands the session to Results.
  Future<void> _finish(Emitter<MockTestState> emit) async {
    _stopTicking();
    emit(state.copyWith(finishing: true));
    // Wait only for transcripts still running (most finished during speech).
    final watch = Stopwatch()..start();
    final done = await Future.wait(_jobs.values.map((j) => j.result));
    _log('finish waited ${watch.elapsedMilliseconds} ms for transcripts');

    final order = [
      for (final q in state.script.interviewQuestions)
        _key(TestPartKind.interview, q),
      _key(TestPartKind.longTurn, state.script.cueCard.topic),
      for (final q in state.script.discussionQuestions)
        _key(TestPartKind.discussion, q),
    ];
    final answers = [...done.map((t) => t.answer)]
      ..sort(
        (a, b) => order
            .indexOf(_key(a.part, a.question))
            .compareTo(order.indexOf(_key(b.part, b.question))),
      );
    // Debug builds only (_log is assert-based): every transcript in test
    // order, to measure Whisper against a read-aloud text (eval/README.md).
    // Split into short lines: logcat cuts lines at ~1000 characters.
    for (final (i, a) in answers.indexed) {
      final text = a.transcript.text;
      _log(
        'transcript #${i + 1} ${a.part.name} '
        '(${a.transcript.duration.inSeconds} s, ${a.transcript.wordCount} '
        'words, ${(text.length / 600).ceil()} parts)',
      );
      for (var p = 0; p * 600 < text.length; p++) {
        final end = (p + 1) * 600 < text.length ? (p + 1) * 600 : text.length;
        _log('TX ${i + 1}.${p + 1} ${text.substring(p * 600, end)}');
      }
    }
    emit(
      state.copyWith(
        answers: answers,
        transcribing: const {},
        stage: MockTestStage.finished,
        session: MockTestSession(
          examId: _examId,
          script: state.script,
          answers: answers,
          notes: state.notes,
          scope: state.scope,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- shared

  void _onTicked(_Ticked event, Emitter<MockTestState> emit) {
    switch (state) {
      case MockTestState(interviewStatus: InterviewStatus.recording)
          when state.stage.isQuestions:
        final seconds = state.recordingSeconds + 1;
        emit(state.copyWith(recordingSeconds: seconds));
        if (seconds >= maxInterviewAnswerSeconds) {
          add(const MockTestMicPressed()); // auto-stop a long Part 1 answer
        }
      case MockTestState(stage: MockTestStage.longTurn):
        final left = state.secondsLeft - 1;
        emit(state.copyWith(secondsLeft: left < 0 ? 0 : left));
        if (left <= 0) {
          add(
            state.longTurnStatus == LongTurnStatus.preparing
                ? const MockTestSpeakingStarted()
                : const MockTestFinishPressed(),
          );
        }
      default:
        break;
    }
  }

  void _onLevelChanged(_LevelChanged event, Emitter<MockTestState> emit) {
    if (!state.isRecording) return;
    final levels = [...state.levels, event.level];
    emit(
      state.copyWith(
        levels: levels.length > _waveformLength
            ? levels.sublist(levels.length - _waveformLength)
            : levels,
      ),
    );
  }

  void _onAnswerTranscribed(
    _AnswerTranscribed event,
    Emitter<MockTestState> emit,
  ) {
    final answer = event.result.answer;
    final key = _key(answer.part, answer.question);
    if (_jobs[key]?.id != event.jobId) return; // superseded by a re-record
    final isCurrent =
        state.stage.isQuestions &&
        answer.part == state.questionPart &&
        answer.question == state.currentQuestion;
    emit(
      state.copyWith(
        answers: [
          ...state.answers.where(
            (a) => !(a.part == answer.part && a.question == answer.question),
          ),
          answer,
        ],
        transcribing: {...state.transcribing}..remove(answer.question),
        errorMessage: isCurrent && event.result.error != null
            ? () => event.result.error
            : null,
      ),
    );
  }

  /// Asks for the mic if needed, then starts recording and live
  /// transcription. False if not allowed.
  Future<bool> _startRecording(Emitter<MockTestState> emit) async {
    switch (await _recorder.requestPermission()) {
      case MicPermission.granted:
        break;
      case MicPermission.denied:
        emit(
          state.copyWith(
            errorMessage: () =>
                'BandUp needs the microphone to hear your answers.',
          ),
        );
        return false;
      case MicPermission.permanentlyDenied:
        emit(
          state.copyWith(
            micBlocked: true,
            errorMessage: () =>
                'Microphone access is off. Turn it on in Settings to answer.',
          ),
        );
        return false;
    }
    final Stream<Uint8List> pcm;
    try {
      pcm = await _recorder.start();
    } on Object catch (e) {
      emit(state.copyWith(errorMessage: () => 'Could not start recording: $e'));
      return false;
    }
    final live = _live = IncrementalTranscriber(_speech, window: liveWindow);
    final pcmDone = _pcmDone = Completer<void>();
    _pcmSub = pcm.listen(
      live.add,
      onDone: pcmDone.complete,
      onError: (Object _) {},
      cancelOnError: false,
    );
    emit(state.copyWith(micBlocked: false, errorMessage: () => null));
    _levelSub = _recorder.levels().listen((l) => add(_LevelChanged(l)));
    if (state.stage.isQuestions) _startTicking();
    return true;
  }

  /// Stops recording and hands the answer to a background transcription
  /// job; returns at once (the job reports back with [_AnswerTranscribed]).
  Future<void> _stopAnswer(
    TestPartKind part,
    String question,
    Emitter<MockTestState> emit,
  ) async {
    if (state.stage.isQuestions) _stopTicking();
    await _levelSub?.cancel();
    _levelSub = null;

    final live = _live;
    final pcmDone = _pcmDone;
    _live = null;
    _pcmDone = null;
    final path = await _recorder.stop();
    // Every recorded chunk must reach the transcriber before finishing it.
    await pcmDone?.future.timeout(const Duration(seconds: 2), onTimeout: () {});
    await _pcmSub?.cancel();
    _pcmSub = null;
    if (live == null || path == null) return;

    final id = _nextJobId++;
    final result = live.finish().then((r) {
      final (transcript, error) = switch (r) {
        Ok(:final value) => (value, null),
        Err(:final failure) => (
          Transcript(
            text: '',
            duration: Duration(
              microseconds: live.totalBytes * 1000000 ~/ (16000 * 2),
            ),
          ),
          failure.message,
        ),
      };
      return _Transcribed(
        Answer(
          part: part,
          question: question,
          audioPath: path,
          transcript: transcript,
        ),
        error,
      );
    });
    _jobs[_key(part, question)] = (id: id, result: result);
    emit(state.copyWith(transcribing: {...state.transcribing, question}));
    unawaited(
      result.then((r) {
        if (!isClosed) add(_AnswerTranscribed(id, r));
      }),
    );
  }

  Future<void> _say(String text) async {
    if (await _voice.speak(text) case Ok(:final value) when value.isNotEmpty) {
      try {
        await _player.playWav(value);
      } on Object {
        // Playback is a nice-to-have: the question is also shown as text.
      }
    }
  }

  void _startTicking() {
    _ticks?.cancel();
    _ticks = _ticker().listen((_) => add(const _Ticked()));
  }

  void _stopTicking() {
    _ticks?.cancel();
    _ticks = null;
  }

  void _log(String message) {
    assert(() {
      // ignore: avoid_print
      print('[MockTest] $message');
      return true;
    }());
  }

  @override
  Future<void> close() async {
    _stopTicking();
    await _levelSub?.cancel();
    await _pcmSub?.cancel();
    await _recorder.stop();
    await _player.stop();
    await _recorder.dispose();
    await _player.dispose();
    return super.close();
  }
}

/// A finished background transcription.
final class _Transcribed {
  const _Transcribed(this.answer, this.error);
  final Answer answer;
  final String? error;
}
