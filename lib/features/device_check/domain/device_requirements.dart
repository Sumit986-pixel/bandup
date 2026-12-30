import '../../../core/ai/model_catalog.dart';
import 'device_info.dart';

/// Why a device cannot run the on-device models.
enum DeviceCheckFailureReason {
  unsupportedOs,
  insufficientRam,
  insufficientStorage,
}

/// Gates for running the models on-device (Android 11+, "Needs 3 GB" RAM).
class DeviceRequirements {
  DeviceRequirements({
    this.minSdkInt = 30,
    this.minRamGb = 3,
    this.minRamMb = 2800,
    int? downloadSizeMb,
    this.storageHeadroomMb = 500,
  }) : downloadSizeMb = downloadSizeMb ?? ModelCatalog.totalSizeMb;

  /// Android 11.
  final int minSdkInt;

  /// RAM requirement shown to the user ("Needs 3 GB").
  final int minRamGb;

  /// Actual gate. Phones report less than their spec (a "3 GB" phone reports
  /// ~2.8 GB), so the gate sits a little below [minRamGb].
  final int minRamMb;

  /// Total one-time model download (see [ModelCatalog]).
  final int downloadSizeMb;

  /// Extra space kept free for recordings, temp files and the OS.
  final int storageHeadroomMb;

  int get requiredStorageMb => downloadSizeMb + storageHeadroomMb;

  bool osOk(DeviceInfo info) =>
      info.sdkInt == null || info.sdkInt! >= minSdkInt;
  bool ramOk(DeviceInfo info) => info.totalRamMb >= minRamMb;
  bool storageOk(DeviceInfo info) => info.freeStorageMb >= requiredStorageMb;

  /// First gate the device fails, or null if it passes all of them.
  DeviceCheckFailureReason? evaluate(DeviceInfo info) {
    if (!osOk(info)) return DeviceCheckFailureReason.unsupportedOs;
    if (!ramOk(info)) return DeviceCheckFailureReason.insufficientRam;
    if (!storageOk(info)) return DeviceCheckFailureReason.insufficientStorage;
    return null;
  }
}
