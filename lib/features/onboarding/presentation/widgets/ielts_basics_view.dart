import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/widgets/screen_back_button.dart';
import '../../../../exams/exam_module.dart';

/// Page 2: "How the test works". All copy comes from the [ExamModule].
class IeltsBasicsView extends StatelessWidget {
  const IeltsBasicsView({
    super.key,
    required this.exam,
    required this.onBack,
    required this.onSkip,
  });

  final ExamModule exam;
  final VoidCallback onBack;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final secondary = text.bodyMedium?.copyWith(color: AppColors.textSecondary);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ScreenBackButton(onPressed: onBack),
              TextButton(
                onPressed: onSkip,
                style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                child: const Text('Skip'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            exam.name.toUpperCase(),
            style: text.bodySmall?.copyWith(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 1,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'How the test works',
            style: text.headlineMedium?.copyWith(fontSize: 28),
          ),
          const SizedBox(height: 8),
          Text(
            exam.summary,
            style: secondary?.copyWith(fontSize: 14, height: 1.5),
          ),
          const SizedBox(height: 18),
          for (final part in exam.parts) ...[
            if (part.number > 1) const SizedBox(height: 10),
            _PartCard(part: part),
          ],
          const SizedBox(height: 18),
          Text(
            'Scored on ${exam.criteria.length} equal criteria',
            style: text.bodyMedium?.copyWith(
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          _CriteriaGrid(criteria: exam.criteria),
          const SizedBox(height: 10),
          Text(
            exam.scoringNote,
            style: secondary?.copyWith(fontSize: 12, height: 1.45),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

class _PartCard extends StatelessWidget {
  const _PartCard({required this.part});

  final TestPart part;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '${part.number}',
                style: const TextStyle(
                  fontFamily: AppFonts.heading,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          part.title,
                          style: text.bodyMedium?.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        part.durationLabel,
                        style: text.bodySmall?.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    part.description,
                    style: text.bodyMedium?.copyWith(
                      fontSize: 13,
                      height: 1.45,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 2-column grid of pale indigo tiles; tiles in a row share the same height.
class _CriteriaGrid extends StatelessWidget {
  const _CriteriaGrid({required this.criteria});

  final List<String> criteria;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium?.copyWith(
      fontSize: 13,
      height: 1.3,
      fontWeight: FontWeight.w600,
      color: AppColors.primaryInk,
    );
    Widget tile(String label) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(label, style: style),
    );

    return Column(
      spacing: 8,
      children: [
        for (var i = 0; i < criteria.length; i += 2)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Expanded(child: tile(criteria[i])),
                Expanded(
                  child: i + 1 < criteria.length
                      ? tile(criteria[i + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
