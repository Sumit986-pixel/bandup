import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// 84px round button: indigo mic to start, red with a white square to stop,
/// spinner while the answer is being transcribed.
class RecordButton extends StatelessWidget {
  const RecordButton({
    super.key,
    required this.recording,
    required this.busy,
    required this.onPressed,
  });

  final bool recording;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: recording ? 'Stop answer' : 'Start answer',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: busy ? null : onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: recording ? AppColors.error : AppColors.primary,
            border: Border.all(color: AppColors.testSurfaceHigh, width: 6),
          ),
          alignment: Alignment.center,
          child: busy
              ? const SizedBox.square(
                  dimension: 28,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: Colors.white,
                  ),
                )
              : recording
              ? Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(6),
                  ),
                )
              : const Icon(
                  Icons.mic_none_rounded,
                  size: 30,
                  color: Colors.white,
                ),
        ),
      ),
    );
  }
}

/// Live input level as bars (Part 2 "Speak now" box).
class Waveform extends StatelessWidget {
  const Waveform({super.key, required this.levels, this.bars = 24});

  final List<double> levels;
  final int bars;

  @override
  Widget build(BuildContext context) {
    final padded = [
      ...List<double>.filled((bars - levels.length).clamp(0, bars), 0),
      ...levels,
    ];
    return Semantics(
      label: 'Recording your voice',
      excludeSemantics: true,
      child: Container(
        height: 128,
        decoration: BoxDecoration(
          color: AppColors.testInput,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 4,
          children: [
            for (final level in padded.take(bars))
              AnimatedContainer(
                duration: const Duration(milliseconds: 100),
                width: 5,
                height: 12 + 60 * level,
                decoration: BoxDecoration(
                  color: AppColors.primaryMuted,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// "0:42" from seconds.
String formatClock(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
