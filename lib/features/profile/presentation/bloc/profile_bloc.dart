import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/result.dart';
import '../../domain/profile.dart';
import '../../domain/profile_repository.dart';

part 'profile_event.dart';
part 'profile_state.dart';

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  ProfileBloc({required this._repository}) : super(const ProfileState()) {
    on<ProfileStarted>(_onStarted);
    on<ProfileNameChanged>(
      (e, emit) => emit(state.copyWith(name: e.name, errorMessage: () => null)),
    );
    on<ProfileTargetBandSelected>(
      (e, emit) => emit(state.copyWith(targetBand: e.band)),
    );
    on<ProfileTestDateChanged>(
      (e, emit) => emit(state.copyWith(testDate: () => e.date)),
    );
    on<ProfileFirstLanguageChanged>(
      (e, emit) => emit(state.copyWith(firstLanguage: e.language)),
    );
    on<ProfileSubmitted>(_onSubmitted);
  }

  final ProfileRepository _repository;

  Future<void> _onStarted(
    ProfileStarted event,
    Emitter<ProfileState> emit,
  ) async {
    final result = await _repository.get();
    switch (result) {
      case Ok(value: final Profile p):
        emit(
          ProfileState(
            status: ProfileStatus.editing,
            name: p.name,
            targetBand: p.targetBand,
            testDate: p.testDate,
            firstLanguage: p.firstLanguage,
          ),
        );
      case Ok():
        // No profile yet: empty form.
        emit(state.copyWith(status: ProfileStatus.editing));
      case Err():
        // Can't read the old one; let the student fill the form again.
        emit(state.copyWith(status: ProfileStatus.editing));
    }
  }

  Future<void> _onSubmitted(
    ProfileSubmitted event,
    Emitter<ProfileState> emit,
  ) async {
    if (!state.isValid || state.status == ProfileStatus.saving) return;
    emit(
      state.copyWith(status: ProfileStatus.saving, errorMessage: () => null),
    );

    final result = await _repository.save(
      Profile(
        name: state.name.trim(),
        targetBand: state.targetBand,
        firstLanguage: state.firstLanguage,
        testDate: state.testDate,
      ),
    );
    switch (result) {
      case Ok():
        emit(state.copyWith(status: ProfileStatus.saved));
      case Err(:final failure):
        emit(
          state.copyWith(
            status: ProfileStatus.error,
            errorMessage: () => failure.message,
          ),
        );
    }
  }
}
