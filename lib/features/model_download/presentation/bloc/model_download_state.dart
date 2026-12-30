part of 'model_download_bloc.dart';

enum ModelStatus { waiting, downloading, verifying, done }

/// One row on the download screen.
class ModelProgress extends Equatable {
  const ModelProgress({
    required this.spec,
    this.receivedBytes = 0,
    this.status = ModelStatus.waiting,
  });

  final ModelSpec spec;
  final int receivedBytes;
  final ModelStatus status;

  double get fraction => spec.sizeBytes == 0
      ? 0
      : (receivedBytes / spec.sizeBytes).clamp(0.0, 1.0);

  ModelProgress copyWith({int? receivedBytes, ModelStatus? status}) =>
      ModelProgress(
        spec: spec,
        receivedBytes: receivedBytes ?? this.receivedBytes,
        status: status ?? this.status,
      );

  @override
  List<Object?> get props => [spec, receivedBytes, status];
}

/// Sealed: idle, downloading, loading, ready and error are different screens
/// (heading, ring, button all change).
sealed class ModelDownloadState extends Equatable {
  const ModelDownloadState();

  @override
  List<Object?> get props => [];
}

/// Before the first check of what is already on disk.
final class ModelDownloadIdle extends ModelDownloadState {
  const ModelDownloadIdle();
}

/// Shared by every state that shows the model rows.
sealed class ModelDownloadWithModels extends ModelDownloadState {
  const ModelDownloadWithModels(this.models);

  final List<ModelProgress> models;

  int get receivedBytes => models.fold(0, (s, m) => s + m.receivedBytes);
  int get totalBytes => models.fold(0, (s, m) => s + m.spec.sizeBytes);
  double get fraction =>
      totalBytes == 0 ? 0 : (receivedBytes / totalBytes).clamp(0.0, 1.0);

  @override
  List<Object?> get props => [models];
}

final class ModelDownloadDownloading extends ModelDownloadWithModels {
  const ModelDownloadDownloading(super.models, {this.paused = false});

  final bool paused;

  @override
  List<Object?> get props => [models, paused];
}

/// Everything downloaded and verified; loading the AI into memory.
final class ModelDownloadLoadingModel extends ModelDownloadWithModels {
  const ModelDownloadLoadingModel(super.models);
}

final class ModelDownloadReady extends ModelDownloadWithModels {
  const ModelDownloadReady(super.models);
}

final class ModelDownloadError extends ModelDownloadWithModels {
  const ModelDownloadError(this.failure, super.models);

  final Failure failure;

  @override
  List<Object?> get props => [failure, models];
}
