import '../../../core/errors/result.dart';
import 'device_info.dart';

/// Reads RAM, storage and OS facts about the current device.
abstract interface class DeviceRepository {
  Future<Result<DeviceInfo>> check();
}
