import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../exams/exam_module.dart';
import '../bloc/mock_test_bloc.dart';
import '../widgets/record_button.dart';
import 'part1_page.dart' show goToStage;
import '../widgets/test_top_bar.dart';

/// Screen 8: Part 2 cue card. Layout: docs/mockups/08_part2_cue_card.png.
class Part2Page extends StatelessWidget {
  const Part2Page({super.key});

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
              builder: (context, state) => _Part2Body(state: state),
            ),
          ),
        ),
      ),
    );
  }
}

class _Part2Body extends StatelessWidget {
  const _Part2Body({required this.state});

  final MockTestState state;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<MockTestBloc>();
    final status = state.longTurnStatus;
    final preparing = status == LongTurnStatus.preparing;
    final processing = status == LongTurnStatus.processing;
    final toPart3 = state.nextStage == MockTestStage.discussion;
    final hint = Theme.of(context).textTheme.bodySmall
        ?.copyWith(fontSize: 13, height: 1.45, color: AppColors.primaryBorder);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TestTopBar(
            title: 'Part 2 · Long turn',
            onClose: () async {
              if (await confirmEndTest(context) && context.mounted) {
                context.go(AppRoutes.home);
              }
            },
          ),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _Countdown(
                        secondsLeft: state.secondsLeft,
                        total: preparing
                            ? MockTestBloc.prepSeconds
                            : MockTestBloc.longTurnSeconds,
                        color: preparing
                            ? AppColors.amberBright
                            : AppColors.speakRing,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              switch (status) {
                                LongTurnStatus.preparing => 'Prepare',
                                LongTurnStatus.speaking => 'Speak now',
                                LongTurnStatus.processing => 'Well done',
                              },
                              style: const TextStyle(
                                fontFamily: AppFonts.heading,
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.3,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(switch (status) {
                              LongTurnStatus.preparing =>
                                '1 minute to plan. Note a few keywords.',
                              LongTurnStatus.speaking => 'Talk for up to 2 minutes. The examiner will stop you.',
                              LongTurnStatus.processing =>
                                toPart3
                                    ? 'On to Part 3…'
                                    : 'Writing down your answer…',
                            }, style: hint),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _CueCardView(card: state.script.cueCard),
                  const SizedBox(height: 12),
                  if (preparing)
                    _NotesField(
                      initial: state.notes,
                      onChanged: (v) => bloc.add(MockTestNotesChanged(v)),
                    )
                  else
                    Waveform(levels: state.levels),
                  if (state.errorMessage case final error?) ...[
                    const SizedBox(height: 10),
                    Text(
                      error,
                      style: hint?.copyWith(color: AppColors.speakRing),
                    ),
                    if (state.micBlocked)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: () =>
                              bloc.add(const MockTestOpenSettingsPressed()),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                          ),
                          child: const Text('Open settings'),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (preparing)
            FilledButton(
              onPressed: () => bloc.add(const MockTestSpeakingStarted()),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.primaryDark,
                textStyle: const TextStyle(
                  fontFamily: AppFonts.body,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              child: const Text('I am ready, start speaking'),
            )
          else
            FilledButton.icon(
              onPressed: processing
                  ? null
                  : () => bloc.add(const MockTestFinishPressed()),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
                disabledBackgroundColor: AppColors.error.withValues(alpha: 0.5),
                disabledForegroundColor: Colors.white,
                textStyle: const TextStyle(
                  fontFamily: AppFonts.body,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              icon: processing
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  : Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
              label: Text(switch ((processing, toPart3)) {
                (true, true) => 'Opening Part 3…',
                (true, false) => 'Preparing feedback…',
                (false, true) => 'Finish, go to Part 3',
                (false, false) => 'Finish and get feedback',
              }),
            ),
        ],
      ),
    );
  }
}

/// White card: CUE CARD label, topic, "You should say:" bullets, closing.
class _CueCardView extends StatelessWidget {
  const _CueCardView({required this.card});

  final CueCard card;

  @override
  Widget build(BuildContext context) {
    const body = TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 14,
      height: 1.6,
      color: AppColors.textPrimary,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'CUE CARD',
            style: TextStyle(
              fontFamily: AppFonts.body,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            card.topic,
            style: const TextStyle(
              fontFamily: AppFonts.heading,
              fontSize: 21,
              height: 1.25,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'You should say:',
            style: TextStyle(
              fontFamily: AppFonts.body,
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          for (final prompt in card.prompts)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('•  ', style: body),
                  Expanded(child: Text(prompt, style: body)),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Text(card.closing, style: body.copyWith(height: 1.5)),
        ],
      ),
    );
  }
}

class _NotesField extends StatelessWidget {
  const _NotesField({required this.initial, required this.onChanged});

  final String initial;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: AppColors.testSurfaceHigh),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Your notes',
          style: TextStyle(
            fontFamily: AppFonts.body,
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.primaryBorder,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          initialValue: initial,
          onChanged: onChanged,
          minLines: 4,
          maxLines: 4,
          style: const TextStyle(
            fontFamily: AppFonts.body,
            fontSize: 14,
            height: 1.5,
            color: Colors.white,
          ),
          decoration: InputDecoration(
            hintText: 'Keywords only, e.g. title · when · why',
            hintStyle: TextStyle(
              color: AppColors.primaryBorder.withValues(alpha: 0.6),
            ),
            filled: true,
            fillColor: AppColors.testInput,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            enabledBorder: border,
            focusedBorder: border.copyWith(
              borderSide: const BorderSide(color: AppColors.primaryMuted),
            ),
          ),
        ),
      ],
    );
  }
}

/// 88px timer ring: amber while preparing, red while speaking.
class _Countdown extends StatelessWidget {
  const _Countdown({
    required this.secondsLeft,
    required this.total,
    required this.color,
  });

  final int secondsLeft;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Time left',
      value: formatClock(secondsLeft),
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 88,
        child: CustomPaint(
          painter: _CountdownPainter(
            fraction: total == 0 ? 0 : secondsLeft / total,
            color: color,
          ),
          child: Center(
            child: Text(
              formatClock(secondsLeft),
              style: const TextStyle(
                fontFamily: AppFonts.heading,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CountdownPainter extends CustomPainter {
  _CountdownPainter({required this.fraction, required this.color});

  final double fraction;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 8.0;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.shortestSide / 2 - stroke / 2 - 2,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(
      rect,
      0,
      2 * math.pi,
      false,
      paint..color = AppColors.testSurface,
    );
    if (fraction > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * fraction.clamp(0.0, 1.0),
        false,
        paint
          ..color = color
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_CountdownPainter old) =>
      old.fraction != fraction || old.color != color;
}
