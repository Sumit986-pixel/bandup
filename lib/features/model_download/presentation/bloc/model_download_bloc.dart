import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/ai/model_catalog.dart';
import '../../../../core/errors/failure.dart';
import '../../../../core/errors/result.dart';
import '../../domain/model_repository.dart';

part 'model_download_event.dart';
part 'model_download_state.dart';

/// Downloads the models one at a time (catalog order), verifies each, then
/// loads them. Pausing cancels the current download; the partial file stays,
/// so resuming continues where it stopped (also after leaving the screen).
class ModelDownloadBloc extends Bloc<ModelDownloadEvent, ModelDownloadState> {
  ModelDownloadBloc({required this._repository, this.specs = ModelCatalog.all})
    : super(const ModelDownloadIdle()) {
    on<ModelDownloadStarted>(_onStarted);
    on<ModelDownloadPauseToggled>(_onPauseToggled);
    on<_ModelProgressed>(_onProgressed);
    on<_ModelDownloaded>(_onDownloaded);
    on<_ModelFailed>(_onFailed);
  }

  final ModelRepository _repository;
  final List<ModelSpec> specs;

  List<ModelProgress> _models = const [];
  StreamSubscription<Object>? _download;

  Future<void> _onStarted(
    ModelDownloadStarted event,
    Emitter<ModelDownloadState> emit,
  ) async {
    await _stopDownload();
    _models = [
      for (final spec in specs)
        await _repository.isDownloaded(spec)
            ? ModelProgress(
                spec: spec,
                receivedBytes: spec.sizeBytes,
                status: ModelStatus.done,
              )
            : ModelProgress(spec: spec),
    ];
    await _continue(emit);
  }

  Future<void> _onPauseToggled(
    ModelDownloadPauseToggled event,
    Emitter<ModelDownloadState> emit,
  ) async {
    final current = state;
    if (current is! ModelDownloadDownloading) return;
    if (current.paused) {
      await _continue(emit);
    } else {
      await _stopDownload();
      // A row caught mid-download goes back to "waiting" with its bytes.
      _models = [
        for (final m in _models)
          m.status == ModelStatus.downloading
              ? m.copyWith(status: ModelStatus.waiting)
              : m,
      ];
      emit(ModelDownloadDownloading(_models, paused: true));
    }
  }

  void _onProgressed(_ModelProgressed event, Emitter<ModelDownloadState> emit) {
    final current = state;
    if (current is! ModelDownloadDownloading || current.paused) return;
    _update(event.kind, (m) => m.copyWith(receivedBytes: event.receivedBytes));
    emit(ModelDownloadDownloading(_models));
  }

  Future<void> _onDownloaded(
    _ModelDownloaded event,
    Emitter<ModelDownloadState> emit,
  ) async {
    _download = null;
    _update(event.kind, (m) => m.copyWith(status: ModelStatus.verifying));
    emit(ModelDownloadDownloading(_models));

    final spec = specs.firstWhere((s) => s.kind == event.kind);
    switch (await _repository.verify(spec)) {
      case Ok():
        _update(
          event.kind,
          (m) => m.copyWith(
            receivedBytes: spec.sizeBytes,
            status: ModelStatus.done,
          ),
        );
        await _continue(emit);
      case Err(:final failure):
        // The bad file was deleted; its row restarts from zero on retry.
        _update(
          event.kind,
          (m) => m.copyWith(receivedBytes: 0, status: ModelStatus.waiting),
        );
        emit(ModelDownloadError(failure, _models));
    }
  }

  void _onFailed(_ModelFailed event, Emitter<ModelDownloadState> emit) {
    _download = null;
    _models = [
      for (final m in _models)
        m.status == ModelStatus.downloading
            ? m.copyWith(status: ModelStatus.waiting)
            : m,
    ];
    emit(ModelDownloadError(event.failure, _models));
  }

  /// Starts the next model that is not done, or loads them all.
  Future<void> _continue(Emitter<ModelDownloadState> emit) async {
    final next = _models.where((m) => m.status != ModelStatus.done).firstOrNull;
    if (next == null) return _loadAll(emit);

    final kind = next.spec.kind;
    _update(kind, (m) => m.copyWith(status: ModelStatus.downloading));
    emit(ModelDownloadDownloading(_models));

    _download = _repository
        .download(next.spec)
        .listen(
          (p) => add(_ModelProgressed(kind, p.receivedBytes)),
          onError: (Object e) =>
              add(_ModelFailed(e is Failure ? e : UnexpectedFailure('$e'))),
          onDone: () => add(_ModelDownloaded(kind)),
          cancelOnError: true,
        );
  }

  Future<void> _loadAll(Emitter<ModelDownloadState> emit) async {
    emit(ModelDownloadLoadingModel(_models));
    for (final spec in specs) {
      if (await _repository.load(spec) case Err(:final failure)) {
        emit(ModelDownloadError(failure, _models));
        return;
      }
    }
    emit(ModelDownloadReady(_models));
  }

  void _update(ModelKind kind, ModelProgress Function(ModelProgress) change) {
    _models = [for (final m in _models) m.spec.kind == kind ? change(m) : m];
  }

  Future<void> _stopDownload() async {
    final sub = _download;
    _download = null;
    await sub?.cancel();
  }

  @override
  Future<void> close() async {
    await _stopDownload(); // leaving the screen pauses; progress is kept
    return super.close();
  }
}
