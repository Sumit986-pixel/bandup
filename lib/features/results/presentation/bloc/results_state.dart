part of 'results_bloc.dart';

enum FeedbackStatus {
  /// Gemma is writing (Results is already on screen).
  loading,
  ready,
  failed,

  /// Too little speech to review.
  unavailable,
}

/// Sealed (CLAUDE.md screen 9): analyzing, ready and error are different
/// screens with different data.
sealed class ResultsState extends Equatable {
  const ResultsState();

  @override
  List<Object?> get props => [];
}

final class ResultsAnalyzing extends ResultsState {
  const ResultsAnalyzing();
}

final class ResultsReady extends ResultsState {
  const ResultsReady({
    required this.session,
    required this.attempt,
    required this.metrics,
    required this.targetBand,
    required this.headline,
    this.focusMetrics,
    this.focusText = '',
    this.compareWith,
    this.feedbackStatus = FeedbackStatus.loading,
    this.feedback,
    this.feedbackError,
    this.saveFailed = false,
  });

  final MockTestSession session;

  /// This attempt, as saved (bands per criterion, Part 2 numbers).
  final Attempt attempt;

  /// Whole test (shown on Results).
  final SpeechMetrics metrics;

  /// What the Feedback screen reviews: the Part 2 answer if there is one,
  /// else all answers (Part 1/3 practice). Null if Part 2 was silent.
  final SpeechMetrics? focusMetrics;
  final String focusText;
  final double targetBand;

  /// "Up from 5.5–6.0 last time. Fluency is your fastest win."
  final String headline;

  /// Earlier attempt for "Compare attempts" (same cue card if possible).
  final Attempt? compareWith;

  final FeedbackStatus feedbackStatus;
  final SpeakingFeedback? feedback;
  final String? feedbackError;

  /// Shown, but not stored in the history.
  final bool saveFailed;

  Answer? get part2Answer => session.longTurnAnswer;

  /// "Part 2 feedback", "Part 1 feedback", ...
  String get feedbackTitle => switch (session.scope) {
    TestScope.interview => 'Part 1 feedback',
    TestScope.discussion => 'Part 3 feedback',
    _ => 'Part 2 feedback',
  };

  /// A Part 2 answer exists, so "Re-record Part 2" makes sense.
  bool get canRerecordPart2 =>
      session.scope.parts.contains(TestPartKind.longTurn);

  ResultsReady copyWith({
    FeedbackStatus? feedbackStatus,
    SpeakingFeedback? feedback,
    String? Function()? feedbackError,
  }) => ResultsReady(
    session: session,
    attempt: attempt,
    metrics: metrics,
    targetBand: targetBand,
    headline: headline,
    focusMetrics: focusMetrics,
    focusText: focusText,
    compareWith: compareWith,
    feedbackStatus: feedbackStatus ?? this.feedbackStatus,
    feedback: feedback ?? this.feedback,
    feedbackError: feedbackError != null ? feedbackError() : this.feedbackError,
    saveFailed: saveFailed,
  );

  @override
  List<Object?> get props => [
    session,
    attempt,
    metrics,
    focusMetrics,
    focusText,
    targetBand,
    headline,
    compareWith,
    feedbackStatus,
    feedback,
    feedbackError,
    saveFailed,
  ];
}

final class ResultsError extends ResultsState {
  const ResultsError(this.message, {this.canRetake = false});

  final String message;

  /// Offer "Re-record Part 2" (e.g. nothing was heard).
  final bool canRetake;

  @override
  List<Object?> get props => [message, canRetake];
}
