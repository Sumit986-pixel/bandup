part of 'results_bloc.dart';

sealed class ResultsEvent extends Equatable {
  const ResultsEvent();

  @override
  List<Object?> get props => [];
}

/// Score the finished test, save it, then ask the AI for feedback.
final class ResultsStarted extends ResultsEvent {
  const ResultsStarted();
}

/// "Try again" after the AI feedback failed.
final class ResultsFeedbackRetried extends ResultsEvent {
  const ResultsFeedbackRetried();
}
