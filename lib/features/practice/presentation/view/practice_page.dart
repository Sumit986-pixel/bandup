import 'package:flutter/material.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../exams/exam_module.dart';
import '../../../mock_test/domain/mock_test_session.dart';
import '../../../mock_test/presentation/start_test.dart';

/// Practice tab: the full mock or one part on its own. No bloc: it only
/// starts tests.
class PracticePage extends StatelessWidget {
  const PracticePage({super.key});

  @override
  Widget build(BuildContext context) {
    final exam = getIt<ExamModule>();
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
        children: [
          const Text(
            'Practice',
            style: TextStyle(
              fontFamily: AppFonts.heading,
              fontSize: 24,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.4,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Practise one part at a time, or take the whole test. '
            'Everything runs on your phone.',
            style: TextStyle(
              fontFamily: AppFonts.body,
              fontSize: 14,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 16),
          _PracticeCard(
            leading: const Icon(
              Icons.mic_none_rounded,
              color: Colors.white,
              size: 22,
            ),
            highlighted: true,
            title: 'Full mock test',
            subtitle:
                'All ${exam.parts.length} parts, about '
                '${exam.fullTestMinutes} minutes. Updates your estimate.',
            onTap: () => startTest(context, TestRequest.fullMock),
          ),
          for (final part in exam.parts)
            if (TestScope.fromPart(part.number) case final scope?) ...[
              const SizedBox(height: 10),
              _PracticeCard(
                leading: Text(
                  '${part.number}',
                  style: const TextStyle(
                    fontFamily: AppFonts.heading,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                title: '${part.title} · ${part.durationLabel}',
                subtitle: part.description,
                onTap: () => startTest(context, TestRequest(scope)),
              ),
            ],
        ],
      ),
    );
  }
}

class _PracticeCard extends StatelessWidget {
  const _PracticeCard({
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.highlighted = false,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(20);
    final fg = highlighted ? Colors.white : AppColors.textPrimary;
    return Material(
      color: highlighted ? AppColors.primary : AppColors.surface,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            spacing: 14,
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: highlighted
                      ? Colors.white.withValues(alpha: 0.16)
                      : AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: leading,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontFamily: AppFonts.body,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: fg,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontFamily: AppFonts.body,
                        fontSize: 13,
                        height: 1.4,
                        color: highlighted
                            ? AppColors.primaryPale
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: fg),
            ],
          ),
        ),
      ),
    );
  }
}
