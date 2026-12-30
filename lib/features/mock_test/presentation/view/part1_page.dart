import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_fonts.dart';
import '../bloc/mock_test_bloc.dart';
import '../widgets/examiner_avatar.dart';
import '../widgets/record_button.dart';
import '../widgets/test_top_bar.dart';

/// Screen 7: Part 1 interview, also used for Part 3 (discussion: same
/// one-question-at-a-time flow). Layout: docs/mockups/07_part1_interview.png.
/// The [MockTestBloc] comes from the test's ShellRoute (shared by all parts).
class QuestionsPage extends StatelessWidget {
  const QuestionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<MockTestBloc, MockTestState>(
      listenWhen: (a, b) => a.stage != b.stage,
      listener: goToStage,

      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) async {
          if (!didPop && await confirmEndTest(context) && context.mounted) {
            context.go(AppRoutes.home);
          }
        },
        child: Scaffold(
          backgroundColor: AppColors.testBackground,
          body: SafeArea(
            child: BlocBuilder<MockTestBloc, MockTestState>(
              builder: (context, state) => _Part1Body(state: state),
            ),
          ),
        ),
      ),
    );
  }
}

class _Part1Body extends StatelessWidget {
  const _Part1Body({required this.state});

  final MockTestState state;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<MockTestBloc>();
    final status = state.interviewStatus;
    final recording = status == InterviewStatus.recording;
    final isLast = state.questionIndex == state.questionCount - 1;
    final finishing = state.finishing;
    final nextLabel = switch (state.nextStage) {
      MockTestStage.longTurn => 'Go to Part 2',
      MockTestStage.discussion => 'Go to Part 3',
      _ => 'Finish and see results',
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      child: Column(
        children: [
          TestTopBar(
            title:
                'Part ${state.stage.partNumber ?? 1} · Question '
                '${state.questionIndex + 1} of ${state.questionCount}',
            showOnDevice: true,
            onClose: () async {
              if (await confirmEndTest(context) && context.mounted) {
                context.go(AppRoutes.home);
              }
            },
          ),
          const SizedBox(height: 8),
          QuestionProgress(
            count: state.questionCount,
            index: state.questionIndex,
          ),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  const SizedBox(height: 28),
                  ExaminerAvatar(
                    speaking: status == InterviewStatus.examinerSpeaking,
                  ),
                  const SizedBox(height: 24),
                  _QuestionCard(
                    question: state.currentQuestion,
                    visible: state.showQuestionText,
                    onRepeat: recording
                        ? null
                        : () => bloc.add(const MockTestRepeatPressed()),
                    onToggle: () =>
                        bloc.add(const MockTestQuestionTextToggled()),
                  ),
                  const SizedBox(height: 14),
                  _AnswerBox(state: state),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            recording ? '● ${formatClock(state.recordingSeconds)}' : '0:00',
            style: const TextStyle(
              fontFamily: AppFonts.heading,
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(width: 56 + 28), // keeps the mic centred
              RecordButton(
                recording: recording,
                // Transcription never blocks the test (runs in the
                // background); only the very end waits for it.
                busy: finishing,
                onPressed: () => bloc.add(const MockTestMicPressed()),
              ),
              const SizedBox(width: 28),
              _NextButton(
                tooltip: isLast ? nextLabel : 'Next question',
                onPressed: finishing
                    ? null
                    : () => bloc.add(const MockTestNextPressed()),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            switch (status) {
              _ when finishing => 'Preparing your results…',
              InterviewStatus.examinerSpeaking => 'Listen to the question',
              InterviewStatus.waitingForAnswer => 'Tap the mic to answer',
              InterviewStatus.recording => 'Tap to finish your answer',
              InterviewStatus.answered when !isLast =>
                'Tap → for the next question',
              InterviewStatus.answered => switch (state.nextStage) {
                MockTestStage.longTurn => 'Tap → for Part 2',
                MockTestStage.discussion => 'Tap → for Part 3',
                _ => 'Tap → to see your results',
              },
            },
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(fontSize: 13, color: AppColors.primaryBorder),
          ),
        ],
      ),
    );
  }
}

/// Follows the test to the screen for its current stage.
void goToStage(BuildContext context, MockTestState state) {
  switch (state.stage) {
    case MockTestStage.interview:
      context.go(AppRoutes.part1);
    case MockTestStage.longTurn:
      context.go(AppRoutes.part2);
    case MockTestStage.discussion:
      context.go(AppRoutes.part3);
    case MockTestStage.finished:
      context.go(AppRoutes.results, extra: state.session);
  }
}

/// White card: the question, "Repeat" and "Hide text"/"Show text".
class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.question,
    required this.visible,
    required this.onRepeat,
    required this.onToggle,
  });

  final String question;
  final bool visible;
  final VoidCallback? onRepeat;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final chipStyle = TextButton.styleFrom(
      backgroundColor: AppColors.primarySoft,
      foregroundColor: AppColors.primaryDark,
      disabledForegroundColor: AppColors.primaryDark.withValues(alpha: 0.4),
      minimumSize: const Size(0, 40),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      textStyle: const TextStyle(
        fontFamily: AppFonts.body,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
    );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            // Hidden text trains listening, like the real test.
            visible ? question : 'Listen to the examiner…',
            style: TextStyle(
              fontFamily: AppFonts.heading,
              fontSize: 22,
              height: 1.3,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.3,
              color: visible ? AppColors.textPrimary : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: onRepeat,
                style: chipStyle,
                icon: const Icon(Icons.replay_rounded, size: 16),
                label: const Text('Repeat'),
              ),
              TextButton(
                onPressed: onToggle,
                style: chipStyle,
                child: Text(visible ? 'Hide text' : 'Show text'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Dashed box under the question: "Hearing you" / "Your answer".
class _AnswerBox extends StatelessWidget {
  const _AnswerBox({required this.state});

  final MockTestState state;

  @override
  Widget build(BuildContext context) {
    final answer = state.currentAnswer?.transcript.text;
    final (label, text) = switch (state.interviewStatus) {
      InterviewStatus.recording => (
        'Hearing you',
        'Speak naturally. Your words appear when you finish.',
      ),
      _ when state.isTranscribingCurrent => (
        'Your answer',
        'Writing it down… You can go on to the next question.',
      ),
      _ when answer != null && answer.isNotEmpty => ('Your answer', answer),
      InterviewStatus.answered => (
        'Your answer',
        "We couldn't make out any words. Tap the mic to try again.",
      ),
      _ => (
        'Your answer',
        'Your words appear here after you answer. Audio stays on this phone.',
      ),
    };
    final error = state.errorMessage;

    return CustomPaint(
      painter: _DashedBorder(),
      child: Container(
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 84),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label.toUpperCase(),
              style: const TextStyle(
                fontFamily: AppFonts.body,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: AppColors.primaryMuted,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              text,
              style: const TextStyle(
                fontFamily: AppFonts.body,
                fontSize: 14,
                height: 1.5,
                color: AppColors.primaryPale,
              ),
            ),
            if (error != null) ...[
              const SizedBox(height: 8),
              Text(
                error,
                style: const TextStyle(
                  fontFamily: AppFonts.body,
                  fontSize: 13,
                  height: 1.4,
                  color: AppColors.speakRing,
                ),
              ),
              if (state.micBlocked)
                TextButton(
                  onPressed: () => context.read<MockTestBloc>().add(
                    const MockTestOpenSettingsPressed(),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.zero,
                  ),
                  child: const Text('Open settings'),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _NextButton extends StatelessWidget {
  const _NextButton({required this.tooltip, required this.onPressed});

  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      style: IconButton.styleFrom(
        backgroundColor: AppColors.testSurface,
        disabledBackgroundColor: AppColors.testSurface.withValues(alpha: 0.5),
        fixedSize: const Size(56, 56),
      ),
      icon: const Icon(Icons.arrow_forward, size: 22, color: Colors.white),
    );
  }
}

/// 1px dashed rounded border (#3B3690, radius 18), as in the mockup.
class _DashedBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)),
      );
    final paint = Paint()
      ..color = AppColors.testSurfaceHigh
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 7) {
        canvas.drawPath(metric.extractPath(d, d + 4), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => false;
}
