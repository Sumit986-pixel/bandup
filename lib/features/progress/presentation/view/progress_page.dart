import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../exams/exam_module.dart';
import '../../../profile/domain/profile_repository.dart';
import '../../../results/domain/attempt.dart';
import '../../../results/domain/attempt_repository.dart';
import '../../../results/presentation/widgets/criterion_bar.dart';
import '../bloc/progress_bloc.dart';

/// Progress tab: band trend, criteria averages and test history.
class ProgressPage extends StatelessWidget {
  const ProgressPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProgressBloc(
        attempts: getIt<AttemptRepository>(),
        profiles: getIt<ProfileRepository>(),
        examId: getIt<ExamModule>().id,
      )..add(const ProgressStarted()),
      child: const ProgressView(),
    );
  }
}

class ProgressView extends StatelessWidget {
  const ProgressView({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: BlocBuilder<ProgressBloc, ProgressState>(
        builder: (context, state) => switch (state) {
          ProgressLoading() => const Center(child: CircularProgressIndicator()),
          ProgressError(:final failure) => _Message(
            icon: Icons.error_outline,
            text: failure.message,
            action: TextButton(
              onPressed: () =>
                  context.read<ProgressBloc>().add(const ProgressStarted()),
              child: const Text('Try again'),
            ),
          ),
          ProgressLoaded() when state.isEmpty => const _Message(
            icon: Icons.show_chart_rounded,
            text:
                'Your progress shows up here after your first mock test or '
                'practice.',
          ),
          ProgressLoaded() => RefreshIndicator(
            onRefresh: () async =>
                context.read<ProgressBloc>().add(const ProgressStarted()),
            child: _Dashboard(state: state),
          ),
        },
      ),
    );
  }
}

class _Dashboard extends StatelessWidget {
  const _Dashboard({required this.state});

  final ProgressLoaded state;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
      children: [
        const _Title('Progress'),
        const SizedBox(height: 16),
        _Card(
          title: 'Full mock estimates',
          child: state.fullMocks.isEmpty
              ? const Text(
                  'Take a full mock test to start your trend line.',
                  style: _muted,
                )
              : _TrendChart(attempts: state.fullMocks, target: state.target),
        ),
        if (state.averages.isNotEmpty) ...[
          const SizedBox(height: 12),
          _Card(
            title:
                'Criteria (average of your last '
                '${state.fullMocks.length.clamp(1, ProgressBloc.recentForAverages)} '
                '${state.fullMocks.length == 1 ? 'mock' : 'mocks'})',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final c in state.averages)
                  CriterionRow(criterion: c, target: state.target),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        _Card(
          title: 'History',
          child: Column(
            children: [
              for (final (i, a) in state.history.indexed) ...[
                if (i > 0) const Divider(height: 1, color: AppColors.divider),
                _HistoryRow(attempt: a),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Estimated range per full mock (shaded) with its middle line, and a
/// dashed target line. Band 4 to 9 on the y axis.
class _TrendChart extends StatelessWidget {
  const _TrendChart({required this.attempts, required this.target});

  final List<Attempt> attempts;
  final double target;

  @override
  Widget build(BuildContext context) {
    List<FlSpot> spots(double Function(Attempt a) y) => [
      for (final (i, a) in attempts.indexed) FlSpot(i.toDouble(), y(a)),
    ];
    LineChartBarData line(
      List<FlSpot> s, {
      required Color color,
      double width = 0,
      bool dots = false,
    }) => LineChartBarData(
      spots: s,
      color: color,
      barWidth: width,
      isCurved: false,
      dotData: FlDotData(show: dots),
    );

    final last = attempts.last;
    return Semantics(
      label:
          'Full mock estimates, oldest to newest: '
          '${attempts.map((a) => a.band.toString()).join(', ')}. '
          'Target ${target.toStringAsFixed(1)}.',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Latest ${last.band} · target ${target.toStringAsFixed(1)}',
            style: _muted,
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 160,
            child: LineChart(
              LineChartData(
                minY: 4,
                maxY: 9,
                minX: 0,
                maxX: attempts.length == 1
                    ? 1
                    : (attempts.length - 1).toDouble(),
                lineTouchData: const LineTouchData(enabled: false),
                gridData: FlGridData(
                  drawVerticalLine: false,
                  horizontalInterval: 1,
                  getDrawingHorizontalLine: (_) =>
                      const FlLine(color: AppColors.track, strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(),
                  rightTitles: const AxisTitles(),
                  bottomTitles: const AxisTitles(),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      reservedSize: 24,
                      getTitlesWidget: (value, meta) => SideTitleWidget(
                        meta: meta,
                        child: Text('${value.toInt()}', style: _axis),
                      ),
                    ),
                  ),
                ),
                extraLinesData: ExtraLinesData(
                  horizontalLines: [
                    HorizontalLine(
                      y: target,
                      color: AppColors.textPrimary,
                      strokeWidth: 1.5,
                      dashArray: [6, 4],
                    ),
                  ],
                ),
                betweenBarsData: [
                  BetweenBarsData(
                    fromIndex: 0,
                    toIndex: 1,
                    color: AppColors.primaryBorder.withValues(alpha: 0.6),
                  ),
                ],
                lineBarsData: [
                  line(spots((a) => a.band.min), color: Colors.transparent),
                  line(spots((a) => a.band.max), color: Colors.transparent),
                  line(
                    spots((a) => a.band.mid),
                    color: AppColors.primary,
                    width: 2.5,
                    dots: true,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.attempt});

  final Attempt attempt;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  attempt.scope.label,
                  style: const TextStyle(
                    fontFamily: AppFonts.body,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  attempt.cueCardTopic.isEmpty
                      ? formatShortDate(attempt.completedAt)
                      : '${formatShortDate(attempt.completedAt)} · '
                            '${attempt.cueCardTopic}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _muted.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: attempt.isFullMock
                  ? AppColors.primarySoft
                  : AppColors.track,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${attempt.band}',
              style: TextStyle(
                fontFamily: AppFonts.heading,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: attempt.isFullMock
                    ? AppColors.primaryDark
                    : AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const _muted = TextStyle(
  fontFamily: AppFonts.body,
  fontSize: 13,
  height: 1.45,
  color: AppColors.textSecondary,
);

const _axis = TextStyle(
  fontFamily: AppFonts.body,
  fontSize: 11,
  color: AppColors.textSecondary,
);

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontFamily: AppFonts.heading,
      fontSize: 24,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.4,
      color: AppColors.textPrimary,
    ),
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontFamily: AppFonts.body,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        child,
      ],
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          Icon(icon, size: 40, color: AppColors.textSecondary),
          Text(text, textAlign: TextAlign.center, style: _muted),
          ?action,
        ],
      ),
    ),
  );
}
