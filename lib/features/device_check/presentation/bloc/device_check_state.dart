part of 'device_check_bloc.dart';

/// Sealed: each state is a different screen with different data.
sealed class DeviceCheckState extends Equatable {
  const DeviceCheckState();

  @override
  List<Object?> get props => [];
}

final class DeviceCheckChecking extends DeviceCheckState {
  const DeviceCheckChecking();
}

final class DeviceCheckPassed extends DeviceCheckState {
  const DeviceCheckPassed(this.info);

  final DeviceInfo info;

  @override
  List<Object?> get props => [info];
}

/// The device was read but fails a gate (OS, RAM or storage).
final class DeviceCheckFailed extends DeviceCheckState {
  const DeviceCheckFailed(this.reason, this.info);

  final DeviceCheckFailureReason reason;
  final DeviceInfo info;

  @override
  List<Object?> get props => [reason, info];
}

/// The device could not be read at all (platform error).
final class DeviceCheckError extends DeviceCheckState {
  const DeviceCheckError(this.failure);

  final Failure failure;

  @override
  List<Object?> get props => [failure];
}
