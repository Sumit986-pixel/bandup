import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../domain/attempt_comparison.dart';
import '../../domain/next_steps.dart';
import '../bloc/feedback_cubit.dart';
import '../bloc/results_bloc.dart';
import '../widgets/highlighted_transcript.dart';
import 'results_page.dart' show againRequest, startAgain;

/// Screen 10: Part 2 feedback + compare attempts.
/// Layout: docs/mockups/10_feedback_compare.png.
class FeedbackPage extends StatelessWidget {
  const FeedbackPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: BlocBuilder<ResultsBloc, ResultsState>(
            builder: (context, results) {
              if (results is! ResultsReady) {
                return const Center(child: CircularProgressIndicator());
              }
              return BlocBuilder<FeedbackCubit, FeedbackViewState>(
                builder: (context, view) => _Body(results: results, view: view),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.results, required this.view});

  final ResultsReady results;
  final FeedbackViewState view;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<FeedbackCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 4,
          children: [
            Transform.translate(
              offset: const Offset(-10, 0),
              child: IconButton(
                tooltip: 'Back',
                onPressed: () => context.pop(),
                icon: const Icon(
                  Icons.arrow_back,
                  size: 22,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Text(
              results.feedbackTitle,
              style: const TextStyle(
                fontFamily: AppFonts.heading,
                fontSize: 22,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.4,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _Tabs(selected: view.tab, onSelected: cubit.selectTab),
        const SizedBox(height: 14),
        Expanded(
          child: SingleChildScrollView(
            child: switch (view.tab) {
              FeedbackTab.feedback => _FeedbackTab(
                results: results,
                playing: view.playing,
              ),
              FeedbackTab.compare => _CompareTab(results: results),
            },
          ),
        ),
        const SizedBox(height: 12),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () =>
                    startAgain(context, againRequest(results.session)),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  backgroundColor: AppColors.surface,
                  foregroundColor: AppColors.textPrimary,
                  side: const BorderSide(color: AppColors.border, width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  textStyle: const TextStyle(
                    fontFamily: AppFonts.body,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                icon: const Icon(Icons.replay, size: 18),
                label: Text(results.canRerecordPart2 ? 'Re-record' : 'Again'),
              ),
            ),
            Expanded(
              child: FilledButton(
                onPressed: () => context.go(AppRoutes.home),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  textStyle: const TextStyle(
                    fontFamily: AppFonts.body,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: const Text('Done'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.selected, required this.onSelected});

  final FeedbackTab selected;
  final ValueChanged<FeedbackTab> onSelected;

  @override
  Widget build(BuildContext context) {
    Widget tab(FeedbackTab t, String label) {
      final on = t == selected;
      return Expanded(
        child: Semantics(
          selected: on,
          button: true,
          child: GestureDetector(
            onTap: () => onSelected(t),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? AppColors.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: AppFonts.body,
                  fontSize: 14,
                  fontWeight: on ? FontWeight.w700 : FontWeight.w600,
                  color: on ? AppColors.textPrimary : AppColors.textSecondary,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.track,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          tab(FeedbackTab.feedback, 'Feedback'),
          tab(FeedbackTab.compare, 'Compare attempts'),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
    ),
    child: child,
  );
}

const _cardTitle = TextStyle(
  fontFamily: AppFonts.body,
  fontSize: 13,
  fontWeight: FontWeight.w700,
  color: AppColors.textPrimary,
);

const _small = TextStyle(
  fontFamily: AppFonts.body,
  fontSize: 13,
  height: 1.45,
  color: AppColors.textSecondary,
);

class _FeedbackTab extends StatelessWidget {
  const _FeedbackTab({required this.results, required this.playing});

  final ResultsReady results;
  final bool playing;

  @override
  Widget build(BuildContext context) {
    final answer = results.part2Answer;
    final metrics = results.focusMetrics;
    final feedback = results.feedback;
    final text = results.focusText.trim();
    final tips = metrics == null
        ? const <Tip>[]
        : NextSteps.build(
            metrics,
            feedback: feedback,
            // "Use all your time" only applies to the 2-minute long turn.
            fullTurn: answer != null
                ? const Duration(minutes: 2)
                : Duration.zero,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(child: Text('Your answer', style: _cardTitle)),
                  if (answer != null)
                    _PlayButton(
                      playing: playing,
                      label: formatDuration(answer.transcript.duration),
                      onPressed: () => context
                          .read<FeedbackCubit>()
                          .togglePlayback(answer.audioPath),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (text.isEmpty)
                const Text("We couldn't hear an answer.", style: _small)
              else ...[
                HighlightedTranscript(
                  text: text,
                  upgrades: feedback?.upgrades ?? const [],
                ),
                const SizedBox(height: 10),
                TranscriptLegend(
                  showUpgrades: feedback?.upgrades.isNotEmpty ?? false,
                ),
              ],
            ],
          ),
        ),
        if (metrics != null)
          _Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tips.length == 1
                      ? '1 thing to fix next'
                      : '${tips.length} things to fix next',
                  style: _cardTitle,
                ),
                const SizedBox(height: 12),
                for (final (i, tip) in tips.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _TipRow(number: i + 1, tip: tip),
                  ),
                if (tips.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 12),
                    child: Text(
                      'Nothing big stands out. Keep practising new topics.',
                      style: _small,
                    ),
                  ),
                _AiStatus(results: results),
              ],
            ),
          ),
        if (feedback != null && feedback.strengths.isNotEmpty)
          _Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                const Text('What went well', style: _cardTitle),
                for (final s in feedback.strengths)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.check_circle,
                          size: 16,
                          color: AppColors.success,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          s,
                          style: _small.copyWith(color: AppColors.textBody),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Progress / error line for the on-device AI examiner.
class _AiStatus extends StatelessWidget {
  const _AiStatus({required this.results});

  final ResultsReady results;

  @override
  Widget build(BuildContext context) {
    return switch (results.feedbackStatus) {
      FeedbackStatus.loading => const Row(
        spacing: 10,
        children: [
          SizedBox.square(
            dimension: 14,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          Expanded(
            child: Text(
              'The on-device examiner is reading your answer…',
              style: _small,
            ),
          ),
        ],
      ),
      FeedbackStatus.failed => Row(
        children: [
          Expanded(
            child: Text(
              "Couldn't write AI tips this time.",
              style: _small.copyWith(color: AppColors.errorDark),
            ),
          ),
          TextButton(
            onPressed: () =>
                context.read<ResultsBloc>().add(const ResultsFeedbackRetried()),
            child: const Text('Try again'),
          ),
        ],
      ),
      FeedbackStatus.ready ||
      FeedbackStatus.unavailable => const SizedBox.shrink(),
    };
  }
}

class _TipRow extends StatelessWidget {
  const _TipRow({required this.number, required this.tip});

  final int number;
  final Tip tip;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '$number',
            style: const TextStyle(
              fontFamily: AppFonts.body,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryDark,
            ),
          ),
        ),
        Expanded(
          child: Text.rich(
            TextSpan(
              style: _small.copyWith(color: AppColors.textPrimary),
              children: [
                if (tip.title.isNotEmpty)
                  TextSpan(
                    text: '${tip.title} ',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                TextSpan(
                  text: tip.detail,
                  style: TextStyle(
                    color: tip.title.isEmpty
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton({
    required this.playing,
    required this.label,
    required this.onPressed,
  });

  final bool playing;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: playing ? 'Stop your answer' : 'Play your answer, $label',
      excludeSemantics: true,
      child: Material(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onPressed,
          child: SizedBox(
            height: 36,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  Icon(
                    playing ? Icons.stop_rounded : Icons.play_arrow_rounded,
                    size: 16,
                    color: AppColors.primaryDark,
                  ),
                  Text(
                    label,
                    style: const TextStyle(
                      fontFamily: AppFonts.body,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primaryDark,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompareTab extends StatelessWidget {
  const _CompareTab({required this.results});

  final ResultsReady results;

  @override
  Widget build(BuildContext context) {
    final before = results.compareWith;
    final comparison = before == null
        ? null
        : AttemptComparison.of(before, results.attempt);
    if (comparison == null) {
      return const _Card(
        child: Text(
          'Re-record Part 2 to see your two attempts side by side: '
          'fluency, pace, fillers and pauses.',
          style: _small,
        ),
      );
    }

    const header = TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: AppColors.textSecondary,
    );
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.only(bottom: 10),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.track)),
            ),
            child: const Row(
              children: [
                Expanded(child: SizedBox()),
                Expanded(
                  child: Text(
                    'Attempt 1',
                    textAlign: TextAlign.center,
                    style: header,
                  ),
                ),
                Expanded(
                  child: Text(
                    'Attempt 2',
                    textAlign: TextAlign.center,
                    style: header,
                  ),
                ),
              ],
            ),
          ),
          for (final r in comparison.rows)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: AppColors.divider)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      r.label,
                      style: const TextStyle(
                        fontFamily: AppFonts.body,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      r.before,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontFamily: AppFonts.body,
                        fontSize: 15,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      r.after,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppFonts.body,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: switch (r.change) {
                          MetricChange.better => AppColors.success,
                          MetricChange.worse => AppColors.errorDark,
                          MetricChange.same => AppColors.textPrimary,
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: comparison.improved
                  ? AppColors.successSoft
                  : AppColors.amberPale,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              comparison.message,
              style: _small.copyWith(
                color: comparison.improved
                    ? AppColors.successInk
                    : AppColors.amberInk,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
