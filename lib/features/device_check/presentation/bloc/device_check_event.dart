part of 'device_check_bloc.dart';

sealed class DeviceCheckEvent extends Equatable {
  const DeviceCheckEvent();

  @override
  List<Object?> get props => [];
}

/// Run (or re-run) the device check.
final class DeviceCheckRequested extends DeviceCheckEvent {
  const DeviceCheckRequested();
}
