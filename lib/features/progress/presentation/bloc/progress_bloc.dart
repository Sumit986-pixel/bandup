import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/failure.dart';
import '../../../../core/errors/result.dart';
import '../../../../exams/exam_module.dart';
import '../../../profile/domain/profile_repository.dart';
import '../../../results/domain/attempt.dart';
import '../../../results/domain/attempt_repository.dart';

part 'progress_event.dart';
part 'progress_state.dart';

/// Progress tab: band trend of full mocks, criteria averages, history.
class ProgressBloc extends Bloc<ProgressEvent, ProgressState> {
  ProgressBloc({
    required this._attempts,
    required this._profiles,
    required this._examId,
  }) : super(const ProgressLoading()) {
    on<ProgressStarted>(_onStarted);
  }

  static const defaultTarget = 7.0;

  /// Criteria averages use the most recent full mocks.
  static const recentForAverages = 3;

  final AttemptRepository _attempts;
  final ProfileRepository _profiles;
  final String _examId;

  Future<void> _onStarted(
    ProgressStarted event,
    Emitter<ProgressState> emit,
  ) async {
    emit(const ProgressLoading());
    switch (await _attempts.all()) {
      case Err(:final failure):
        emit(ProgressError(failure));
      case Ok(:final value):
        final all = value.where((a) => a.examId == _examId).toList();
        final target = switch (await _profiles.get()) {
          Ok(value: final p?) => p.targetBand,
          _ => defaultTarget,
        };
        final full = all.where((a) => a.isFullMock).toList();
        emit(
          ProgressLoaded(
            fullMocks: full,
            history: all.reversed.toList(),
            target: target,
            averages: averageCriteria(
              full.length <= recentForAverages
                  ? full
                  : full.sublist(full.length - recentForAverages),
            ),
          ),
        );
    }
  }

  /// Mean of each criterion's range across [attempts], rounded to half
  /// bands (same rounding as IELTS overall). Order of the first attempt.
  static List<CriterionBand> averageCriteria(List<Attempt> attempts) {
    final withCriteria = attempts.where((a) => a.criteria.isNotEmpty).toList();
    if (withCriteria.isEmpty) return const [];
    double half(double x) => (x * 2).round() / 2;
    return [
      for (final c in withCriteria.last.criteria)
        () {
          final ranges = [
            for (final a in withCriteria)
              ?a.criteria.where((x) => x.name == c.name).firstOrNull?.range,
          ];
          final lo = half(
            ranges.map((r) => r.min).reduce((a, b) => a + b) / ranges.length,
          );
          var hi = half(
            ranges.map((r) => r.max).reduce((a, b) => a + b) / ranges.length,
          );
          if (hi <= lo) hi = lo + 0.5;
          return CriterionBand(
            name: c.name,
            shortName: c.shortName,
            range: BandRange(lo, hi),
            isEstimate: c.isEstimate,
          );
        }(),
    ];
  }
}
