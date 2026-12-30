part of 'home_bloc.dart';

/// Sealed: loading, the dashboard, and the error screen look completely different.
sealed class HomeState extends Equatable {
  const HomeState();

  @override
  List<Object?> get props => [];
}

final class HomeLoading extends HomeState {
  const HomeLoading();
}

final class HomeLoaded extends HomeState {
  const HomeLoaded({required this.profile, required this.recentAttempts});

  final Profile profile;

  /// Up to the last [HomeBloc.recentCount] attempts, oldest first.
  final List<Attempt> recentAttempts;

  Attempt? get lastAttempt =>
      recentAttempts.isEmpty ? null : recentAttempts.last;

  @override
  List<Object?> get props => [profile, recentAttempts];
}

final class HomeError extends HomeState {
  const HomeError(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}

/// No profile saved yet (e.g. data was cleared): send the student to Profile.
final class HomeNeedsProfile extends HomeState {
  const HomeNeedsProfile();
}
