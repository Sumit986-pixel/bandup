import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../exams/exam_module.dart';
import '../../../mock_test/domain/mock_test_session.dart';
import '../../../mock_test/presentation/start_test.dart';
import '../../../profile/domain/profile.dart';
import '../../../profile/domain/profile_repository.dart';
import '../../../results/domain/attempt_repository.dart';
import '../bloc/home_bloc.dart';
import '../widgets/estimate_card.dart';
import '../widgets/start_test_card.dart';

/// Screen 4: Home. Layout: docs/mockups/04_home.png.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => HomeBloc(
        profiles: getIt<ProfileRepository>(),
        attempts: getIt<AttemptRepository>(),
        examId: getIt<ExamModule>().id,
      )..add(const HomeStarted()),
      child: const HomeView(),
    );
  }
}

class HomeView extends StatelessWidget {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<HomeBloc, HomeState>(
      listenWhen: (_, state) => state is HomeNeedsProfile,
      listener: (context, _) => context.go(AppRoutes.profile),
      // The bottom bar lives in MainShell (shared by the four tabs).
      child: SafeArea(
        bottom: false,
        child: BlocBuilder<HomeBloc, HomeState>(
          builder: (context, state) => switch (state) {
            HomeLoading() || HomeNeedsProfile() => const Center(
              child: CircularProgressIndicator(),
            ),
            HomeLoaded() => _Dashboard(state: state),
            HomeError(:final failure) => _ErrorView(
              message: failure.message,
              onRetry: () => context.read<HomeBloc>().add(const HomeStarted()),
            ),
          },
        ),
      ),
    );
  }
}

class _Dashboard extends StatelessWidget {
  const _Dashboard({required this.state});

  final HomeLoaded state;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final exam = getIt<ExamModule>();
    final profile = state.profile;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_greeting(DateTime.now())},',
                      style: text.bodyMedium?.copyWith(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      profile.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: AppFonts.heading,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _ExamPicker(exam: exam),
              IconButton(
                tooltip: 'Your data',
                icon: const Icon(
                  Icons.shield_outlined,
                  color: AppColors.textSecondary,
                ),
                onPressed: () async {
                  await context.push(AppRoutes.data);
                  // History may have been deleted there.
                  if (context.mounted) {
                    context.read<HomeBloc>().add(const HomeStarted());
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 18),
          StartTestCard(
            partCount: exam.parts.length,
            minutes: exam.fullTestMinutes,
            onStart: () => startTest(context, TestRequest.fullMock),
          ),
          const SizedBox(height: 22),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text(
                  'Practise one part',
                  style: text.bodyMedium?.copyWith(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                '2–5 min each',
                style: text.bodySmall?.copyWith(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            spacing: 10,
            children: [
              for (final part in exam.parts)
                Expanded(
                  child: _PartTile(
                    part: part,
                    onTap: () => startTest(
                      context,
                      TestRequest(
                        TestScope.fromPart(part.number) ?? TestScope.full,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 22),
          EstimateCard(
            attempts: state.recentAttempts,
            targetBand: profile.targetBand,
            targetLabel: _targetLabel(profile, exam),
            testDate: profile.testDate,
          ),
        ],
      ),
    );
  }

  static String _greeting(DateTime now) => switch (now.hour) {
    < 12 => 'Good morning',
    < 17 => 'Good afternoon',
    _ => 'Good evening',
  };

  /// The top option is shown as "8.0+", like on the Profile screen.
  static String _targetLabel(Profile profile, ExamModule exam) {
    final isTop =
        exam.targetBands.isNotEmpty &&
        profile.targetBand >= exam.targetBands.last;
    return profile.targetBand.toStringAsFixed(1) + (isTop ? '+' : '');
  }
}

/// "IELTS Speaking ▾": only one exam today; the sheet hints more are coming.
class _ExamPicker extends StatelessWidget {
  const _ExamPicker({required this.exam});

  final ExamModule exam;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        backgroundColor: AppColors.surface,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(exam.name),
                trailing: const Icon(Icons.check, color: AppColors.primary),
                onTap: () => Navigator.of(context).pop(),
              ),
              const ListTile(
                enabled: false,
                title: Text('More exams coming soon'),
              ),
            ],
          ),
        ),
      ),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 40),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(
          fontFamily: AppFonts.body,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(exam.name),
          const SizedBox(width: 6),
          const Icon(Icons.keyboard_arrow_down_rounded, size: 16),
        ],
      ),
    );
  }
}

/// White tile: big indigo number + short part name.
class _PartTile extends StatelessWidget {
  const _PartTile({required this.part, required this.onTap});

  final TestPart part;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return Material(
      color: AppColors.surface,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Text(
                '${part.number}',
                style: const TextStyle(
                  fontFamily: AppFonts.heading,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
              Text(
                part.shortTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Something went wrong',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium
                ?.copyWith(fontSize: 22),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
