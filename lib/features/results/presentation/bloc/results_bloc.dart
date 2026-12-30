import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/ai/ai_service.dart';
import '../../../../core/analytics/analytics_service.dart';
import '../../../../core/errors/result.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../exams/exam_module.dart';
import '../../../mock_test/domain/mock_test_session.dart';
import '../../../profile/domain/profile_repository.dart';
import '../../domain/attempt.dart';
import '../../domain/attempt_repository.dart';
import '../../domain/pause_counter.dart';
import '../../domain/speech_analyzer.dart';

part 'results_event.dart';
part 'results_state.dart';

/// Screens 9 + 10. Scores the test in Dart (fast, so Results shows at once),
/// saves the attempt, then lets Gemma write Part 2 feedback in the
/// background; the Feedback screen fills in when it is done.
class ResultsBloc extends Bloc<ResultsEvent, ResultsState> {
  ResultsBloc({
    required this._session,
    required this._exam,
    required this._attempts,
    required this._profiles,
    required this._ai,
    required this._pauses,
    required this._analytics,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       super(const ResultsAnalyzing()) {
    on<ResultsStarted>(_onStarted);
    on<ResultsFeedbackRetried>(_onFeedbackRetried);
  }

  /// Fewer words than this across the test can't be scored honestly.
  static const minWords = 20;

  /// Fewer Part 2 words than this aren't worth sending to the AI.
  static const minFeedbackWords = 10;

  static const defaultTarget = 7.0;

  final MockTestSession _session;
  final ExamModule _exam;
  final AttemptRepository _attempts;
  final ProfileRepository _profiles;
  final AiService _ai;
  final PauseCounter _pauses;
  final AnalyticsService _analytics;
  final DateTime Function() _clock;

  Future<void> _onStarted(
    ResultsStarted event,
    Emitter<ResultsState> emit,
  ) async {
    emit(const ResultsAnalyzing());
    final session = _session;

    // Long pauses come from the audio (on background isolates).
    final pauseCounts = await Future.wait([
      for (final a in session.answers)
        _pauses
            .countLongPauses(a.audioPath)
            .then((r) => r is Ok<int> ? r.value : 0),
    ]);
    var totalPauses = 0;
    var part2Pauses = 0;
    for (final (i, a) in session.answers.indexed) {
      totalPauses += pauseCounts[i];
      if (a.part == TestPartKind.longTurn) part2Pauses += pauseCounts[i];
    }

    final metrics = SpeechAnalyzer.analyze(
      text: session.fullTranscript,
      speakingTime: session.speakingTime,
      longPauses: totalPauses,
    );
    if (metrics.totalWords < minWords) {
      emit(
        const ResultsError(
          "We couldn't hear enough to score this test. Find a quiet place, "
          'hold the phone closer and try again.',
          canRetake: true,
        ),
      );
      return;
    }

    final part2 = session.longTurnAnswer;
    final part2Metrics = part2 == null || part2.transcript.wordCount == 0
        ? null
        : SpeechAnalyzer.analyze(
            text: part2.transcript.text,
            speakingTime: part2.transcript.duration,
            longPauses: part2Pauses,
          );

    // What the Feedback screen reviews: the Part 2 answer when there is one
    // (full mock, Part 2 practice), otherwise everything (Part 1/3 practice).
    final focusMetrics = part2 != null ? part2Metrics : metrics;
    final focusText = part2 != null
        ? part2.transcript.text
        : session.fullTranscript;

    final report = _exam.score(metrics);
    final part2Fluency = part2Metrics == null
        ? null
        : _exam.score(part2Metrics).criteria.first.range;
    final attempt = Attempt(
      examId: _exam.id,
      completedAt: _clock(),
      band: report.overall,
      criteria: report.criteria,
      scope: session.scope,
      cueCardTopic: session.script.cueCard.topic,
      part2: part2Metrics == null || part2Fluency == null
          ? null
          : AnswerStats(
              fluency: part2Fluency,
              wordsPerMinute: part2Metrics.wordsPerMinute.round(),
              fillers: part2Metrics.fillerCount,
              longPauses: part2Metrics.longPauseCount,
              talkTime: part2Metrics.speakingTime,
            ),
    );

    final history = switch (await _attempts.all()) {
      Ok(:final value) => value.where((a) => a.examId == _exam.id).toList(),
      Err() => const <Attempt>[],
    };
    final saved = await _attempts.add(attempt);
    final target = switch (await _profiles.get()) {
      Ok(:final value?) => value.targetBand,
      _ => defaultTarget,
    };

    final sameCard = history
        .where((a) => a.cueCardTopic == attempt.cueCardTopic && a.part2 != null)
        .lastOrNull;
    final previous = switch (session.scope) {
      TestScope.full => history.where((a) => a.isFullMock).lastOrNull,
      TestScope.longTurn => sameCard,
      final scope => history.where((a) => a.scope == scope).lastOrNull,
    };

    emit(
      ResultsReady(
        session: session,
        attempt: attempt,
        metrics: metrics,
        focusMetrics: focusMetrics,
        focusText: focusText,
        targetBand: target,
        headline: headline(attempt, previous: previous, now: _clock()),
        // Compare attempts is about Part 2 (same cue card if possible).
        compareWith: attempt.part2 == null
            ? null
            : sameCard ?? history.where((a) => a.part2 != null).lastOrNull,
        feedbackStatus:
            focusMetrics == null || focusMetrics.totalWords < minFeedbackWords
            ? FeedbackStatus.unavailable
            : FeedbackStatus.loading,
        saveFailed: saved is Err,
      ),
    );
    await _analytics.logEvent('mock_test_scored', {
      'exam': _exam.id,
      'band_min': report.overall.min,
      'band_max': report.overall.max,
      'scope': session.scope.name,
    });

    await _generateFeedback(emit);
  }

  Future<void> _onFeedbackRetried(
    ResultsFeedbackRetried event,
    Emitter<ResultsState> emit,
  ) async {
    if (state case ResultsReady(feedbackStatus: FeedbackStatus.failed)) {
      await _generateFeedback(emit);
    }
  }

  Future<void> _generateFeedback(Emitter<ResultsState> emit) async {
    final ready = state;
    if (ready is! ResultsReady ||
        ready.feedbackStatus == FeedbackStatus.unavailable) {
      return;
    }
    final text = ready.focusText;
    emit(
      ready.copyWith(
        feedbackStatus: FeedbackStatus.loading,
        feedbackError: () => null,
      ),
    );
    final result = await _ai.evaluate(text, _exam, task: _task);
    final current = state;
    if (current is! ResultsReady) return;
    switch (result) {
      case Ok(value: final feedback):
        // A 1B model sometimes "quotes" words the student never said: keep
        // only upgrades whose phrase is really in the transcript.
        final lower = text.toLowerCase();
        emit(
          current.copyWith(
            feedbackStatus: FeedbackStatus.ready,
            feedback: feedback.copyWith(
              upgrades: [
                for (final u in feedback.upgrades)
                  if (lower.contains(u.from.toLowerCase())) u,
              ],
            ),
          ),
        );
      case Err(:final failure):
        emit(
          current.copyWith(
            feedbackStatus: FeedbackStatus.failed,
            feedbackError: () => failure.message,
          ),
        );
    }
  }

  /// What the student was asked, so the AI can spot skipped points.
  String get _task => _session.longTurnAnswer != null
      ? _session.script.cueCard.asText
      : 'Questions: ${_session.answers.map((a) => a.question).join(' / ')}';

  /// "Up from 5.5–6.0 last week. Fluency is your fastest win."
  static String headline(
    Attempt attempt, {
    required Attempt? previous,
    required DateTime now,
  }) {
    final parts = <String>[];
    if (previous == null) {
      parts.add(
        attempt.isFullMock
            ? 'Your first estimate.'
            : 'Based on ${_partName(attempt.scope)} only, so treat it as a '
                  'rough guide.',
      );
    } else {
      final when = _when(previous.completedAt, now);
      final (before, after, what) = attempt.scope == TestScope.longTurn
          ? (previous.part2?.fluency, attempt.part2?.fluency, 'Part 2 fluency')
          : (previous.band, attempt.band, '');
      if (before != null && after != null) {
        final prefix = what.isEmpty ? '' : '$what: ';
        parts.add(switch (after.mid.compareTo(before.mid)) {
          > 0 => '${prefix}Up from $before $when.',
          < 0 => '${prefix}Down from $before $when.',
          _ => '${prefix}Same as $when.',
        });
      }
    }
    final weakest = attempt.criteria
        .where((c) => !c.isEstimate)
        .fold<CriterionBand?>(
          null,
          (low, c) => low == null || c.range.mid < low.range.mid ? c : low,
        );
    if (weakest != null) parts.add('${weakest.shortName} is your fastest win.');
    return parts.join(' ');
  }

  static String _partName(TestScope scope) => switch (scope) {
    TestScope.interview => 'Part 1',
    TestScope.longTurn => 'Part 2',
    TestScope.discussion => 'Part 3',
    TestScope.full => 'the full test',
  };

  static String _when(DateTime then, DateTime now) {
    final days = daysBetween(then, now);
    return switch (days) {
      <= 0 => 'earlier today',
      1 => 'yesterday',
      < 7 => '$days days ago',
      < 14 => 'last week',
      _ => 'on ${formatShortDate(then)}',
    };
  }
}
