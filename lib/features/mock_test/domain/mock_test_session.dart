import 'package:equatable/equatable.dart';

import '../../../core/ai/speech_service.dart';
import '../../../exams/exam_module.dart';

enum TestPartKind { interview, longTurn, discussion }

/// Which parts a test covers: the whole mock, or one part as practice.
enum TestScope {
  full,
  interview,
  longTurn,
  discussion;

  /// Parts run for this scope, in order.
  List<TestPartKind> get parts => switch (this) {
    full => TestPartKind.values,
    interview => const [TestPartKind.interview],
    longTurn => const [TestPartKind.longTurn],
    discussion => const [TestPartKind.discussion],
  };

  /// e.g. "Full mock", "Part 2 practice".
  String get label => switch (this) {
    full => 'Full mock',
    interview => 'Part 1 practice',
    longTurn => 'Part 2 practice',
    discussion => 'Part 3 practice',
  };

  static TestScope? fromPart(int number) => switch (number) {
    1 => interview,
    2 => longTurn,
    3 => discussion,
    _ => null,
  };
}

/// What to start: a scope, and optionally a fixed cue card (re-record).
class TestRequest extends Equatable {
  const TestRequest(this.scope, {this.cueCard});

  static const fullMock = TestRequest(TestScope.full);

  final TestScope scope;
  final CueCard? cueCard;

  @override
  List<Object?> get props => [scope, cueCard];
}

/// One recorded, transcribed answer.
class Answer extends Equatable {
  const Answer({
    required this.part,
    required this.question,
    required this.audioPath,
    required this.transcript,
  });

  final TestPartKind part;
  final String question;

  /// WAV on this phone (temp storage); never uploaded.
  final String audioPath;
  final Transcript transcript;

  @override
  List<Object?> get props => [part, question, audioPath, transcript];
}

/// Everything the Results screen needs from a finished test.
class MockTestSession extends Equatable {
  const MockTestSession({
    required this.examId,
    required this.script,
    required this.answers,
    this.notes = '',
    this.scope = TestScope.full,
  });

  final String examId;
  final MockTestScript script;
  final List<Answer> answers;

  /// Part 2 preparation notes.
  final String notes;

  final TestScope scope;

  /// The Part 2 answer, if one was recorded.
  Answer? get longTurnAnswer =>
      answers.where((a) => a.part == TestPartKind.longTurn).firstOrNull;

  /// All answers joined, for the feedback model.
  String get fullTranscript => answers
      .where((a) => a.transcript.text.isNotEmpty)
      .map((a) => a.transcript.text)
      .join('\n');

  Duration get speakingTime =>
      answers.fold(Duration.zero, (sum, a) => sum + a.transcript.duration);

  @override
  List<Object?> get props => [examId, script, answers, notes, scope];
}
