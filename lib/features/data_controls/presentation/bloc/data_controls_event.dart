part of 'data_controls_bloc.dart';

sealed class DataControlsEvent extends Equatable {
  const DataControlsEvent();

  @override
  List<Object?> get props => [];
}

/// Measure what is stored.
final class DataControlsStarted extends DataControlsEvent {
  const DataControlsStarted();
}

/// Delete one kind of data (the screen has already asked to confirm).
final class DataDeleteRequested extends DataControlsEvent {
  const DataDeleteRequested(this.item);

  final DataItem item;

  @override
  List<Object?> get props => [item];
}
