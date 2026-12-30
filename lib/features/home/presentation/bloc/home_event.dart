part of 'home_bloc.dart';

sealed class HomeEvent extends Equatable {
  const HomeEvent();

  @override
  List<Object?> get props => [];
}

/// Load (or reload) the profile and recent attempts.
final class HomeStarted extends HomeEvent {
  const HomeStarted();
}
