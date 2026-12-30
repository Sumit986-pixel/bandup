import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../core/ai/ai_service.dart';
import '../../core/ai/speech_service.dart';
import '../../core/analytics/analytics_service.dart';
import '../../core/ai/voice_service.dart';
import '../../exams/exam_module.dart';
import '../../features/mock_test/domain/audio_player_service.dart';
import '../../features/mock_test/domain/audio_recorder_service.dart';
import '../../features/mock_test/domain/mock_test_session.dart';
import '../../features/profile/domain/profile_repository.dart';
import '../../features/results/domain/attempt_repository.dart';
import '../../features/results/domain/pause_counter.dart';
import '../../features/results/presentation/bloc/feedback_cubit.dart';
import '../../features/results/presentation/bloc/results_bloc.dart';
import '../../features/results/presentation/view/feedback_page.dart';
import '../../features/results/presentation/view/results_page.dart';
import '../../features/mock_test/presentation/bloc/mock_test_bloc.dart';
import '../../features/mock_test/presentation/view/part1_page.dart';
import '../../features/mock_test/presentation/view/part2_page.dart';
import '../../features/data_controls/presentation/view/data_controls_page.dart';
import '../../features/learn/presentation/view/learn_page.dart';
import '../../features/practice/presentation/view/practice_page.dart';
import '../../features/progress/presentation/view/progress_page.dart';
import '../di/injection.dart';
import '../widgets/main_shell.dart';

import '../../features/device_check/presentation/view/device_check_page.dart';
import '../../features/home/presentation/view/home_page.dart';
import '../../features/model_download/presentation/view/model_download_page.dart';
import '../../features/onboarding/presentation/view/onboarding_page.dart';
import '../../features/profile/presentation/view/profile_page.dart';
import 'app_routes.dart';

/// Built in `main` after Firebase and DI are ready.
/// [initialLocation] is Home for returning students, Welcome otherwise.
GoRouter createRouter({required String initialLocation}) => GoRouter(
  initialLocation: initialLocation,
  // Logs a screen_view per route (screen name = route path).
  observers: [FirebaseAnalyticsObserver(analytics: FirebaseAnalytics.instance)],
  routes: [
    // Welcome and IELTS basics are two pages of one pager.
    GoRoute(path: AppRoutes.welcome, builder: (_, _) => const OnboardingPage()),
    GoRoute(
      path: AppRoutes.ieltsBasics,
      builder: (_, _) => const OnboardingPage(initialPage: 1),
    ),
    GoRoute(path: AppRoutes.profile, builder: (_, _) => const ProfilePage()),
    GoRoute(path: AppRoutes.data, builder: (_, _) => const DataControlsPage()),
    // The four bottom-bar tabs; each keeps its state while switching.
    StatefulShellRoute.indexedStack(
      builder: (_, _, shell) => MainShell(navigationShell: shell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(path: AppRoutes.home, builder: (_, _) => const HomePage()),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.practice,
              builder: (_, _) => const PracticePage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.progress,
              builder: (_, _) => const ProgressPage(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: AppRoutes.learn,
              builder: (_, _) => const LearnPage(),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      path: AppRoutes.deviceCheck,
      builder: (_, _) => const DeviceCheckPage(),
    ),
    GoRoute(
      path: AppRoutes.modelDownload,
      builder: (_, _) => const ModelDownloadPage(),
    ),
    // All parts of one test share one MockTestBloc. The TestRequest (full
    // mock, one part, or a Part 2 re-record) comes in as the route extra
    // of the first test screen; the bloc is created once from it.
    ShellRoute(
      builder: (_, state, child) => BlocProvider(
        create: (_) => _mockTestBloc(switch (state.extra) {
          final TestRequest r => r,
          _ => TestRequest.fullMock,
        })..add(const MockTestStarted()),
        child: child,
      ),
      routes: [
        GoRoute(
          path: AppRoutes.part1,
          builder: (_, _) => const QuestionsPage(),
        ),
        GoRoute(path: AppRoutes.part2, builder: (_, _) => const Part2Page()),
        GoRoute(
          path: AppRoutes.part3,
          builder: (_, _) => const QuestionsPage(),
        ),
      ],
    ),
    // Results needs the finished test; without it (e.g. the app was
    // restored by the OS) there is nothing to show, so go home.
    GoRoute(
      path: AppRoutes.results,
      redirect: (_, state) =>
          state.extra is MockTestSession ? null : AppRoutes.home,
      builder: (_, state) {
        final session = state.extra! as MockTestSession;
        return BlocProvider(
          create: (_) => ResultsBloc(
            session: session,
            exam: getIt<ExamModule>(),
            attempts: getIt<AttemptRepository>(),
            profiles: getIt<ProfileRepository>(),
            ai: getIt<AiService>(),
            pauses: getIt<PauseCounter>(),
            analytics: getIt<AnalyticsService>(),
          )..add(const ResultsStarted()),
          child: ResultsPage(session: session),
        );
      },
    ),
    // Pushed from Results, sharing its bloc (feedback keeps loading there).
    GoRoute(
      path: AppRoutes.feedback,
      redirect: (_, state) =>
          state.extra is ResultsBloc ? null : AppRoutes.home,
      builder: (_, state) => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: state.extra! as ResultsBloc),
          BlocProvider(
            create: (_) => FeedbackCubit(getIt<AudioPlayerService>()),
          ),
        ],
        child: const FeedbackPage(),
      ),
    ),
  ],
);

MockTestBloc _mockTestBloc(TestRequest request) => MockTestBloc(
  exam: getIt<ExamModule>(),
  recorder: getIt<AudioRecorderService>(),
  player: getIt<AudioPlayerService>(),
  speech: getIt<SpeechService>(),
  voice: getIt<VoiceService>(),
  request: request,
);
