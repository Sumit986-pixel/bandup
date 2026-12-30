part of 'model_download_bloc.dart';

sealed class ModelDownloadEvent extends Equatable {
  const ModelDownloadEvent();

  @override
  List<Object?> get props => [];
}

/// Check what is on disk, then download what is missing (also "Try again").
final class ModelDownloadStarted extends ModelDownloadEvent {
  const ModelDownloadStarted();
}

/// "Pause download" / "Resume download".
final class ModelDownloadPauseToggled extends ModelDownloadEvent {
  const ModelDownloadPauseToggled();
}

final class _ModelProgressed extends ModelDownloadEvent {
  const _ModelProgressed(this.kind, this.receivedBytes);
  final ModelKind kind;
  final int receivedBytes;

  @override
  List<Object?> get props => [kind, receivedBytes];
}

final class _ModelDownloaded extends ModelDownloadEvent {
  const _ModelDownloaded(this.kind);
  final ModelKind kind;

  @override
  List<Object?> get props => [kind];
}

final class _ModelFailed extends ModelDownloadEvent {
  const _ModelFailed(this.failure);
  final Failure failure;

  @override
  List<Object?> get props => [failure];
}
