part of 'mock_test_bloc.dart';

sealed class MockTestEvent extends Equatable {
  const MockTestEvent();

  @override
  List<Object?> get props => [];
}

/// Opens the test: the examiner asks the first question.
final class MockTestStarted extends MockTestEvent {
  const MockTestStarted();
}

/// Part 1 mic button: start or stop an answer.
final class MockTestMicPressed extends MockTestEvent {
  const MockTestMicPressed();
}

/// Part 1 arrow: next question (or on to Part 2).
final class MockTestNextPressed extends MockTestEvent {
  const MockTestNextPressed();
}

final class MockTestRepeatPressed extends MockTestEvent {
  const MockTestRepeatPressed();
}

final class MockTestQuestionTextToggled extends MockTestEvent {
  const MockTestQuestionTextToggled();
}

final class MockTestNotesChanged extends MockTestEvent {
  const MockTestNotesChanged(this.notes);
  final String notes;

  @override
  List<Object?> get props => [notes];
}

/// Part 2 "I am ready, start speaking" (also fired when prep time is up).
final class MockTestSpeakingStarted extends MockTestEvent {
  const MockTestSpeakingStarted();
}

/// Part 2 "Finish and get feedback" (also fired when speaking time is up).
final class MockTestFinishPressed extends MockTestEvent {
  const MockTestFinishPressed();
}

final class MockTestOpenSettingsPressed extends MockTestEvent {
  const MockTestOpenSettingsPressed();
}

final class _Ticked extends MockTestEvent {
  const _Ticked();
}

/// A background transcription finished.
final class _AnswerTranscribed extends MockTestEvent {
  const _AnswerTranscribed(this.jobId, this.result);
  final int jobId;
  final _Transcribed result;

  @override
  List<Object?> get props => [jobId];
}

final class _LevelChanged extends MockTestEvent {
  const _LevelChanged(this.level);
  final double level;

  @override
  List<Object?> get props => [level];
}
