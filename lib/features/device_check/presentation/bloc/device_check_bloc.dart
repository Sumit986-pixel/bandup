import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/failure.dart';
import '../../../../core/errors/result.dart';
import '../../domain/device_info.dart';
import '../../domain/device_repository.dart';
import '../../domain/device_requirements.dart';

part 'device_check_event.dart';
part 'device_check_state.dart';

class DeviceCheckBloc extends Bloc<DeviceCheckEvent, DeviceCheckState> {
  DeviceCheckBloc({required this._repository, DeviceRequirements? requirements})
    : requirements = requirements ?? DeviceRequirements(),
      super(const DeviceCheckChecking()) {
    on<DeviceCheckRequested>(_onRequested);
  }

  final DeviceRepository _repository;
  final DeviceRequirements requirements;

  Future<void> _onRequested(
    DeviceCheckRequested event,
    Emitter<DeviceCheckState> emit,
  ) async {
    emit(const DeviceCheckChecking());

    final result = await _repository.check();
    switch (result) {
      case Ok(:final value):
        final reason = requirements.evaluate(value);
        emit(
          reason == null
              ? DeviceCheckPassed(value)
              : DeviceCheckFailed(reason, value),
        );
      case Err(:final failure):
        emit(DeviceCheckError(failure));
    }
  }
}
