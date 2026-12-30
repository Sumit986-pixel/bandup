import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/legal_links.dart';
import '../../../../exams/exam_module.dart';
import '../bloc/onboarding_cubit.dart';
import '../widgets/ielts_basics_view.dart';
import '../widgets/welcome_view.dart';

/// Screens 1–2: Welcome and IELTS basics, swipeable, with the 2-dot indicator.
/// Layout: docs/mockups/01_welcome.png and 02_ielts_basics.png.
class OnboardingPage extends StatelessWidget {
  const OnboardingPage({super.key, this.initialPage = 0});

  final int initialPage;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => OnboardingCubit(initialPage: initialPage),
      child: _OnboardingView(initialPage: initialPage),
    );
  }
}

class _OnboardingView extends StatefulWidget {
  const _OnboardingView({required this.initialPage});

  final int initialPage;

  @override
  State<_OnboardingView> createState() => _OnboardingViewState();
}

class _OnboardingViewState extends State<_OnboardingView> {
  late final PageController _controller = PageController(
    initialPage: widget.initialPage,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _goToPage(int page) => _controller.animateToPage(
    page,
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOut,
  );

  void _finish() => context.go(AppRoutes.profile);

  @override
  Widget build(BuildContext context) {
    final exam = getIt<ExamModule>();
    final cubit = context.read<OnboardingCubit>();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: cubit.pageChanged,
                children: [
                  WelcomeView(onSkip: _finish),
                  IeltsBasicsView(
                    exam: exam,
                    onBack: () => _goToPage(0),
                    onSkip: _finish,
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: LegalLinks(
                links: [LegalLink.terms, LegalLink.privacy],
                prefix: 'By continuing, you agree to our ',
                lastSeparator: ' and ',
                textAlign: TextAlign.center,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  SmoothPageIndicator(
                    controller: _controller,
                    count: OnboardingCubit.pageCount,
                    onDotClicked: _goToPage,
                    // Mockup: active 22x6 pill, inactive 6x6 dot, 6px gap.
                    effect: const ExpandingDotsEffect(
                      dotWidth: 6,
                      dotHeight: 6,
                      expansionFactor: 22 / 6,
                      spacing: 6,
                      radius: 3,
                      activeDotColor: AppColors.primary,
                      dotColor: AppColors.primaryBorder,
                    ),
                  ),
                  BlocBuilder<OnboardingCubit, int>(
                    builder: (context, page) {
                      final last = page == OnboardingCubit.pageCount - 1;
                      return _NextButton(
                        label: last ? 'Get started' : 'Next',
                        onPressed: last ? _finish : () => _goToPage(page + 1),
                      );
                    },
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

/// Compact primary button with a trailing arrow (padding 15x26 in the mockup).
class _NextButton extends StatelessWidget {
  const _NextButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 26),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          const SizedBox(width: 8),
          const Icon(Icons.arrow_forward, size: 18),
        ],
      ),
    );
  }
}
