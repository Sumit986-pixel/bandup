import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:disk_space_plus/disk_space_plus.dart';
import 'package:flutter/foundation.dart';

import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../domain/device_info.dart';
import '../domain/device_repository.dart';

final class DeviceRepositoryImpl implements DeviceRepository {
  DeviceRepositoryImpl({
    DeviceInfoPlugin? deviceInfo,
    DiskSpacePlus? diskSpace,
    Connectivity? connectivity,
  }) : _deviceInfo = deviceInfo ?? DeviceInfoPlugin(),
       _diskSpace = diskSpace ?? DiskSpacePlus(),
       _connectivity = connectivity ?? Connectivity();

  final DeviceInfoPlugin _deviceInfo;
  final DiskSpacePlus _diskSpace;
  final Connectivity _connectivity;

  @override
  Future<Result<DeviceInfo>> check() async {
    try {
      // disk_space_plus returns MB.
      final freeMb = (await _diskSpace.getFreeDiskSpace)?.floor();
      if (freeMb == null) {
        return const Err(DeviceFailure('Could not read free storage.'));
      }
      final connection = _mapConnection(
        await _connectivity.checkConnectivity(),
      );

      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          final a = await _deviceInfo.androidInfo;
          return Ok(
            DeviceInfo(
              model: _androidModelName(a),
              osName: 'Android',
              osVersion: a.version.release,
              sdkInt: a.version.sdkInt,
              cpuArch: _shortAbi(
                a.supportedAbis.isEmpty ? '' : a.supportedAbis.first,
              ),
              totalRamMb: a.physicalRamSize,
              freeStorageMb: freeMb,
              connection: connection,
            ),
          );
        case TargetPlatform.iOS:
          final i = await _deviceInfo.iosInfo;
          return Ok(
            DeviceInfo(
              model: i.modelName,
              osName: 'iOS',
              osVersion: i.systemVersion,
              sdkInt: null,
              cpuArch: 'arm64',
              totalRamMb: i.physicalRamSize,
              freeStorageMb: freeMb,
              connection: connection,
            ),
          );
        default:
          return const Err(DeviceFailure('Unsupported platform.'));
      }
    } on Exception catch (e) {
      return Err(DeviceFailure('Could not read device info: $e'));
    }
  }

  /// "Samsung" + "SM-A346B" is unfriendly, so prefer the device name from
  /// Settings (usually the marketing name, e.g. "Galaxy A34 5G").
  String _androidModelName(AndroidDeviceInfo a) {
    final brand = a.manufacturer.isEmpty
        ? ''
        : '${a.manufacturer[0].toUpperCase()}${a.manufacturer.substring(1)}';
    final name = a.name.trim().isNotEmpty ? a.name.trim() : a.model;
    return name.toLowerCase().startsWith(brand.toLowerCase())
        ? name
        : '$brand $name'.trim();
  }

  /// "arm64-v8a" -> "arm64", "armeabi-v7a" -> "arm32".
  String _shortAbi(String abi) => switch (abi) {
    'arm64-v8a' => 'arm64',
    'armeabi-v7a' || 'armeabi' => 'arm32',
    '' => 'unknown',
    _ => abi,
  };

  DeviceConnection _mapConnection(List<ConnectivityResult> results) {
    if (results.contains(ConnectivityResult.wifi) ||
        results.contains(ConnectivityResult.ethernet)) {
      return DeviceConnection.wifi;
    }
    if (results.contains(ConnectivityResult.mobile)) {
      return DeviceConnection.mobile;
    }
    if (results.isEmpty || results.every((r) => r == ConnectivityResult.none)) {
      return DeviceConnection.offline;
    }
    return DeviceConnection.other;
  }
}
