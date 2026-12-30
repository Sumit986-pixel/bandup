import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/failure.dart';
import '../../../../core/errors/result.dart';
import '../../../profile/domain/profile.dart';
import '../../../profile/domain/profile_repository.dart';
import '../../../results/domain/attempt.dart';
import '../../../results/domain/attempt_repository.dart';

part 'home_event.dart';
part 'home_state.dart';

class HomeBloc extends Bloc<HomeEvent, HomeState> {
  HomeBloc({
    required this._profiles,
    required this._attempts,
    required this._examId,
  }) : super(const HomeLoading()) {
    on<HomeStarted>(_onStarted);
  }

  /// Bars in the "Last 5 mocks" chart.
  static const recentCount = 5;

  final ProfileRepository _profiles;
  final AttemptRepository _attempts;
  final String _examId;

  Future<void> _onStarted(HomeStarted event, Emitter<HomeState> emit) async {
    emit(const HomeLoading());

    final Profile? profile;
    switch (await _profiles.get()) {
      case Err(:final failure):
        emit(HomeError(failure));
        return;
      case Ok(:final value):
        profile = value;
    }
    if (profile == null) {
      emit(const HomeNeedsProfile());
      return;
    }

    switch (await _attempts.all()) {
      case Ok(value: final all):
        // Full mocks only: one-part practice is not a whole-test estimate.
        final forExam = all
            .where((a) => a.examId == _examId && a.isFullMock)
            .toList();
        final recent = forExam.length <= recentCount
            ? forExam
            : forExam.sublist(forExam.length - recentCount);
        emit(HomeLoaded(profile: profile, recentAttempts: recent));
      case Err(:final failure):
        emit(HomeError(failure));
    }
  }
}
