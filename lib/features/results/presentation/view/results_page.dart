import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../exams/exam_module.dart';
import '../../../mock_test/domain/mock_test_session.dart';
import '../bloc/results_bloc.dart';
import '../widgets/criterion_bar.dart';

/// Screen 9: results. Layout: docs/mockups/09_results.png.
class ResultsPage extends StatelessWidget {
  const ResultsPage({super.key, required this.session});

  /// For "Re-record Part 2" / "Practise again".
  final MockTestSession session;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: BlocBuilder<ResultsBloc, ResultsState>(
            builder: (context, state) => switch (state) {
              ResultsAnalyzing() => const _Analyzing(),
              ResultsReady() => _ReadyView(state: state),
              ResultsError(:final message, :final canRetake) => _ErrorView(
                message: message,
                again: canRetake ? againRequest(session) : null,
              ),
            },
          ),
        ),
      ),
    );
  }
}

/// Part 2 again with the same cue card when the test had a Part 2,
/// otherwise the same practice again.
TestRequest againRequest(MockTestSession session) =>
    session.scope.parts.contains(TestPartKind.longTurn)
    ? TestRequest(TestScope.longTurn, cueCard: session.script.cueCard)
    : TestRequest(session.scope);

/// "Re-record Part 2" / "Practise Part 1 again".
String againLabel(TestRequest request) => switch (request.scope) {
  TestScope.longTurn => 'Re-record Part 2',
  TestScope.interview => 'Practise Part 1 again',
  TestScope.discussion => 'Practise Part 3 again',
  TestScope.full => 'Take the test again',
};

void startAgain(BuildContext context, TestRequest request) =>
    context.go(AppRoutes.entryFor(request.scope), extra: request);

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Transform.translate(
          offset: const Offset(-10, 0),
          child: IconButton(
            tooltip: 'Close',
            onPressed: () => context.go(AppRoutes.home),
            icon: const Icon(
              Icons.close,
              size: 22,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        Expanded(
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: AppFonts.body,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 44),
      ],
    );
  }
}

class _Analyzing extends StatelessWidget {
  const _Analyzing();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        _TopBar(title: 'Results'),
        Expanded(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(color: AppColors.primary),
                SizedBox(height: 16),
                Text(
                  'Scoring your answers…',
                  style: TextStyle(
                    fontFamily: AppFonts.body,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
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

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, this.again});

  final String message;
  final TestRequest? again;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _TopBar(title: 'Results'),
        Expanded(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.mic_off_outlined,
                  size: 40,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(height: 12),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: AppFonts.body,
                    fontSize: 15,
                    height: 1.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (again case final request?)
          FilledButton(
            onPressed: () => startAgain(context, request),
            child: Text(againLabel(request)),
          ),
        const SizedBox(height: 6),
        TextButton(
          onPressed: () => context.go(AppRoutes.home),
          child: const Text('Back to home'),
        ),
      ],
    );
  }
}

class _ReadyView extends StatelessWidget {
  const _ReadyView({required this.state});

  final ResultsReady state;
  @override
  Widget build(BuildContext context) {
    final attempt = state.attempt;
    final kind = attempt.scope.label;
    final again = againRequest(state.session);
    final m = state.metrics;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TopBar(title: '$kind · ${formatDayMonth(attempt.completedAt)}'),
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 6),
                _BandCard(
                  band: attempt.band,
                  target: state.targetBand,
                  headline: state.headline,
                ),
                const SizedBox(height: 12),
                _CriteriaCard(
                  criteria: attempt.criteria,
                  target: state.targetBand,
                ),
                const SizedBox(height: 12),
                Row(
                  spacing: 8,
                  children: [
                    _Stat('${m.wordsPerMinute.round()}', 'words/min'),
                    _Stat('${m.longPauseCount}', 'long pauses'),
                    _Stat(
                      '${m.fillerCount}',
                      'fillers',
                      color: AppColors.amberDark,
                    ),
                    _Stat('${(m.wordVariety * 100).round()}%', 'word variety'),
                  ],
                ),
                if (state.saveFailed) ...[
                  const SizedBox(height: 10),
                  const Text(
                    "Couldn't save this result to your history.",
                    style: TextStyle(fontSize: 12, color: AppColors.error),
                  ),
                ],
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
        FilledButton(
          onPressed: () => context.push(
            AppRoutes.feedback,
            extra: context.read<ResultsBloc>(),
          ),
          child: const Text('See detailed feedback'),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 44,
          child: TextButton(
            onPressed: () => startAgain(context, again),
            child: Text(againLabel(again)),
          ),
        ),
      ],
    );
  }
}

class _BandCard extends StatelessWidget {
  const _BandCard({
    required this.band,
    required this.target,
    required this.headline,
  });

  final BandRange band;
  final double target;
  final String headline;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Semantics(
                  label: 'Estimated band $band',
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Estimated band',
                        style: TextStyle(
                          fontFamily: AppFonts.body,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryPale,
                        ),
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '$band',
                          style: const TextStyle(
                            fontFamily: AppFonts.heading,
                            fontSize: 48,
                            height: 1,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -1.5,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    const Text(
                      'Target',
                      style: TextStyle(
                        fontFamily: AppFonts.body,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryPale,
                      ),
                    ),
                    Text(
                      target.toStringAsFixed(1),
                      style: const TextStyle(
                        fontFamily: AppFonts.heading,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            headline,
            style: const TextStyle(
              fontFamily: AppFonts.body,
              fontSize: 13,
              height: 1.45,
              color: AppColors.primaryPale,
            ),
          ),
        ],
      ),
    );
  }
}

class _CriteriaCard extends StatelessWidget {
  const _CriteriaCard({required this.criteria, required this.target});

  final List<CriterionBand> criteria;
  final double target;

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 11,
      color: AppColors.textSecondary,
    );
    final targetLabel = target == target.roundToDouble()
        ? target.toStringAsFixed(0)
        : target.toStringAsFixed(1);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final c in criteria) CriterionRow(criterion: c, target: target),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Band ${CriterionBar.lowBand.toInt()}', style: small),
              Text('Target line at $targetLabel', style: small),
              Text('${CriterionBar.highBand.toInt()}', style: small),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label, {this.color = AppColors.textPrimary});

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontFamily: AppFonts.heading,
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: AppFonts.body,
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
