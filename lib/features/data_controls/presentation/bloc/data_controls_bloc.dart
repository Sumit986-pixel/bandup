import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/result.dart';
import '../../../mock_test/domain/recording_store.dart';
import '../../../model_download/domain/model_repository.dart';
import '../../../profile/domain/profile_repository.dart';
import '../../../results/domain/attempt_repository.dart';

part 'data_controls_event.dart';
part 'data_controls_state.dart';

/// "Your data": what BandUp keeps on this phone, and deleting it.
class DataControlsBloc extends Bloc<DataControlsEvent, DataControlsState> {
  DataControlsBloc({
    required this._models,
    required this._attempts,
    required this._recordings,
    required this._profiles,
  }) : super(const DataControlsState()) {
    on<DataControlsStarted>((e, emit) => _refresh(emit));
    on<DataDeleteRequested>(_onDelete);
  }

  final ModelRepository _models;
  final AttemptRepository _attempts;
  final RecordingStore _recordings;
  final ProfileRepository _profiles;

  Future<void> _refresh(Emitter<DataControlsState> emit) async {
    final modelBytes = await _models.bytesOnDisk();
    final recordingBytes = await _recordings.bytes();
    final attempts = switch (await _attempts.all()) {
      Ok(:final value) => value.length,
      Err() => 0,
    };
    emit(
      state.copyWith(
        status: DataStatus.ready,
        modelBytes: modelBytes,
        recordingBytes: recordingBytes,
        attemptCount: attempts,
        working: () => null,
      ),
    );
  }

  Future<void> _onDelete(
    DataDeleteRequested event,
    Emitter<DataControlsState> emit,
  ) async {
    if (state.working != null) return;
    emit(state.copyWith(working: () => event.item, message: () => null));

    final results = switch (event.item) {
      DataItem.models => [await _models.deleteAll()],
      DataItem.history => [await _attempts.clear()],
      DataItem.recordings => [await _recordings.clear()],
      DataItem.everything => [
        await _recordings.clear(),
        await _attempts.clear(),
        await _models.deleteAll(),
        await _profiles.delete(),
      ],
    };
    final failure = results.whereType<Err<void>>().firstOrNull?.failure;

    await _refresh(emit);
    emit(
      state.copyWith(
        message: () => failure?.message ?? _done(event.item),
        deletedEverything: event.item == DataItem.everything && failure == null,
      ),
    );
  }

  static String _done(DataItem item) => switch (item) {
    DataItem.models => 'AI models deleted.',
    DataItem.history => 'Test history deleted.',
    DataItem.recordings => 'Recordings deleted.',
    DataItem.everything => 'Everything deleted.',
  };
}
