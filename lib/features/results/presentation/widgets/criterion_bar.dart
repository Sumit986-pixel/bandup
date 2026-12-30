import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../exams/exam_module.dart';

/// "Fluency & Coherence      5.5–6.0" + the range bar with the target line.
class CriterionRow extends StatelessWidget {
  const CriterionRow({
    super.key,
    required this.criterion,
    required this.target,
  });

  final CriterionBand criterion;
  final double target;

  @override
  Widget build(BuildContext context) {
    final c = criterion;
    return Semantics(
      label: '${c.name}: ${c.range}${c.isEstimate ? ', estimate' : ''}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    c.name,
                    style: const TextStyle(
                      fontFamily: AppFonts.body,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Text(
                  '${c.range}',
                  style: const TextStyle(
                    fontFamily: AppFonts.heading,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            CriterionBar(
              range: c.range,
              target: target,
              color: c.isEstimate ? AppColors.amber : AppColors.primary,
            ),
            if (c.isEstimate) ...[
              const SizedBox(height: 5),
              const Text(
                'Estimate · on-device pronunciation scoring is limited',
                style: TextStyle(
                  fontFamily: AppFonts.body,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.amberText,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 8px track from band 4 to 9, the range filled in, a dark target tick.
class CriterionBar extends StatelessWidget {
  const CriterionBar({
    super.key,
    required this.range,
    required this.target,
    required this.color,
  });

  static const lowBand = 4.0;
  static const highBand = 9.0;

  final BandRange range;
  final double target;
  final Color color;

  static double position(double band) =>
      ((band - lowBand) / (highBand - lowBand)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final left = position(range.min) * w;
        final width = ((position(range.max) - position(range.min)) * w).clamp(
          w * 0.04,
          w - left,
        );
        return SizedBox(
          height: 14,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 3,
                height: 8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.track,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Positioned(
                left: left,
                width: width,
                top: 3,
                height: 8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Positioned(
                left: position(target) * w - 1,
                width: 2,
                top: 0,
                height: 14,
                child: const ColoredBox(color: AppColors.textPrimary),
              ),
            ],
          ),
        );
      },
    );
  }
}
