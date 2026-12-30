part of 'mock_test_bloc.dart';

enum MockTestStage {
  interview,
  longTurn,
  discussion,
  finished;

  /// Part 1 and Part 3: one question at a time, same screen.
  bool get isQuestions => this == interview || this == discussion;

  /// "Part 1" etc.; null when finished.
  int? get partNumber => switch (this) {
    interview => 1,
    longTurn => 2,
    discussion => 3,
    finished => null,
  };
}

/// Part 1 / Part 3, per question. There is no "processing": transcription runs in the
/// background (see [MockTestState.transcribing]) and never blocks the test.
enum InterviewStatus { examinerSpeaking, waitingForAnswer, recording, answered }

/// Part 2.
enum LongTurnStatus { preparing, speaking, processing }

/// Single class: Part 1 and Part 2 are the same flow and data; only the
/// status, timer and texts change (CLAUDE.md screens 7 + 8 share this bloc).
final class MockTestState extends Equatable {
  const MockTestState({
    required this.script,
    this.scope = TestScope.full,
    this.stage = MockTestStage.interview,
    this.questionIndex = 0,
    this.interviewStatus = InterviewStatus.examinerSpeaking,
    this.longTurnStatus = LongTurnStatus.preparing,
    this.secondsLeft = 0,
    this.recordingSeconds = 0,
    this.showQuestionText = true,
    this.answers = const [],
    this.transcribing = const {},
    this.notes = '',
    this.levels = const [],
    this.errorMessage,
    this.micBlocked = false,
    this.finishing = false,
    this.session,
  });

  final MockTestScript script;
  final TestScope scope;
  final MockTestStage stage;

  // Part 1
  final int questionIndex;
  final InterviewStatus interviewStatus;
  final int recordingSeconds;
  final bool showQuestionText;

  // Part 2
  final LongTurnStatus longTurnStatus;

  /// Countdown for Part 2 (prepare, then speak).
  final int secondsLeft;
  final String notes;

  /// Recent mic levels (0..1) for the waveform, oldest first.
  final List<double> levels;

  final List<Answer> answers;

  /// Questions whose recording is still being transcribed.
  final Set<String> transcribing;

  /// Shown once under the question (mic denied, transcription failed, ...).
  final String? errorMessage;

  /// Mic permanently denied: the UI offers "Open settings".
  final bool micBlocked;

  /// Waiting for the last transcripts before Results.
  final bool finishing;

  /// Set when [stage] is finished.
  final MockTestSession? session;

  /// Questions of the current question stage (Part 1 or Part 3).
  List<String> get questions => stage == MockTestStage.discussion
      ? script.discussionQuestions
      : script.interviewQuestions;

  int get questionCount => questions.length;
  String get currentQuestion => questions[questionIndex];

  TestPartKind get questionPart => stage == MockTestStage.discussion
      ? TestPartKind.discussion
      : TestPartKind.interview;

  /// The answer to the current Part 1/3 question, if recorded.
  Answer? get currentAnswer => answers
      .where((a) => a.part == questionPart && a.question == currentQuestion)
      .firstOrNull;

  /// The stage after [stage] for this scope (skipping parts with no
  /// questions); finished at the end.
  MockTestStage get nextStage {
    final order = [
      for (final p in scope.parts)
        switch (p) {
          TestPartKind.interview when script.interviewQuestions.isNotEmpty =>
            MockTestStage.interview,
          TestPartKind.longTurn => MockTestStage.longTurn,
          TestPartKind.discussion when script.discussionQuestions.isNotEmpty =>
            MockTestStage.discussion,
          _ => null,
        },
    ].nonNulls.toList();
    final i = order.indexOf(stage);
    return i >= 0 && i + 1 < order.length
        ? order[i + 1]
        : MockTestStage.finished;
  }

  /// Recorded (transcript may still be on its way).
  bool hasAnswered(String question) =>
      transcribing.contains(question) ||
      answers.any((a) => a.question == question);

  bool get isTranscribingCurrent => transcribing.contains(currentQuestion);

  bool get isRecording =>
      (stage.isQuestions && interviewStatus == InterviewStatus.recording) ||
      (stage == MockTestStage.longTurn &&
          longTurnStatus == LongTurnStatus.speaking);

  MockTestState copyWith({
    MockTestStage? stage,
    int? questionIndex,
    InterviewStatus? interviewStatus,
    LongTurnStatus? longTurnStatus,
    int? secondsLeft,
    int? recordingSeconds,
    bool? showQuestionText,
    List<Answer>? answers,
    Set<String>? transcribing,
    String? notes,
    List<double>? levels,
    String? Function()? errorMessage,
    bool? micBlocked,
    bool? finishing,
    MockTestSession? session,
  }) => MockTestState(
    script: script,
    scope: scope,
    stage: stage ?? this.stage,
    questionIndex: questionIndex ?? this.questionIndex,
    interviewStatus: interviewStatus ?? this.interviewStatus,
    longTurnStatus: longTurnStatus ?? this.longTurnStatus,
    secondsLeft: secondsLeft ?? this.secondsLeft,
    recordingSeconds: recordingSeconds ?? this.recordingSeconds,
    showQuestionText: showQuestionText ?? this.showQuestionText,
    answers: answers ?? this.answers,
    transcribing: transcribing ?? this.transcribing,
    notes: notes ?? this.notes,
    levels: levels ?? this.levels,
    errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
    micBlocked: micBlocked ?? this.micBlocked,
    finishing: finishing ?? this.finishing,
    session: session ?? this.session,
  );

  @override
  List<Object?> get props => [
    script,
    scope,
    stage,
    questionIndex,
    interviewStatus,
    longTurnStatus,
    secondsLeft,
    recordingSeconds,
    showQuestionText,
    answers,
    transcribing,
    notes,
    levels,
    errorMessage,
    micBlocked,
    finishing,
    session,
  ];
}
