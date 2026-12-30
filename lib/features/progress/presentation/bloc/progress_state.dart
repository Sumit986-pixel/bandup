part of 'progress_bloc.dart';

/// Sealed: loading, the dashboard and an error are different screens.
sealed class ProgressState extends Equatable {
  const ProgressState();

  @override
  List<Object?> get props => [];
}

final class ProgressLoading extends ProgressState {
  const ProgressLoading();
}

final class ProgressLoaded extends ProgressState {
  const ProgressLoaded({
    required this.fullMocks,
    required this.history,
    required this.target,
    required this.averages,
  });

  /// Full mocks, oldest first (the trend chart).
  final List<Attempt> fullMocks;

  /// Everything (mocks and practice), newest first.
  final List<Attempt> history;
  final double target;

  /// Per-criterion average of the latest full mocks.
  final List<CriterionBand> averages;

  bool get isEmpty => history.isEmpty;

  @override
  List<Object?> get props => [fullMocks, history, target, averages];
}

final class ProgressError extends ProgressState {
  const ProgressError(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}
