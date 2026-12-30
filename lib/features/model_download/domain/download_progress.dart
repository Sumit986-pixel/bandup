import 'package:equatable/equatable.dart';

/// Bytes on disk for one model while it downloads (resumed bytes included).
class DownloadProgress extends Equatable {
  const DownloadProgress({
    required this.receivedBytes,
    required this.totalBytes,
  });

  final int receivedBytes;
  final int totalBytes;

  double get fraction =>
      totalBytes == 0 ? 0 : (receivedBytes / totalBytes).clamp(0.0, 1.0);

  @override
  List<Object?> get props => [receivedBytes, totalBytes];
}
