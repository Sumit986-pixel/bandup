import 'package:equatable/equatable.dart';

/// How the phone is currently online. Only affects the download hint, not a gate.
enum DeviceConnection { wifi, mobile, other, offline }

/// Snapshot of the hardware facts the device check needs.
class DeviceInfo extends Equatable {
  const DeviceInfo({
    required this.model,
    required this.osName,
    required this.osVersion,
    required this.sdkInt,
    required this.cpuArch,
    required this.totalRamMb,
    required this.freeStorageMb,
    required this.connection,
  });

  /// e.g. "Samsung Galaxy A34 5G".
  final String model;

  /// "Android" or "iOS".
  final String osName;

  /// e.g. "14".
  final String osVersion;

  /// Android API level; null on iOS.
  final int? sdkInt;

  /// e.g. "arm64".
  final String cpuArch;

  final int totalRamMb;
  final int freeStorageMb;
  final DeviceConnection connection;

  @override
  List<Object?> get props => [
    model,
    osName,
    osVersion,
    sdkInt,
    cpuArch,
    totalRamMb,
    freeStorageMb,
    connection,
  ];
}
