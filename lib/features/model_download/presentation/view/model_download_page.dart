import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/screen_back_button.dart';
import '../../../mock_test/domain/mock_test_session.dart';
import '../../../mock_test/presentation/start_test.dart';
import '../../domain/model_repository.dart';
import '../bloc/model_download_bloc.dart';
import '../widgets/model_row.dart';
import '../widgets/progress_ring.dart';

/// Screen 6: Model download. Layout: docs/mockups/06_model_download.png.
class ModelDownloadPage extends StatelessWidget {
  const ModelDownloadPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          ModelDownloadBloc(repository: getIt<ModelRepository>())
            ..add(const ModelDownloadStarted()),
      child: const ModelDownloadView(),
    );
  }
}

class ModelDownloadView extends StatelessWidget {
  const ModelDownloadView({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<ModelDownloadBloc, ModelDownloadState>(
          builder: (context, state) {
            final models = switch (state) {
              ModelDownloadIdle() => const <ModelProgress>[],
              ModelDownloadWithModels(:final models) => models,
            };
            final fraction = switch (state) {
              ModelDownloadIdle() => 0.0,
              ModelDownloadWithModels() => state.fraction,
            };
            final totalBytes = models.fold(0, (s, m) => s + m.spec.sizeBytes);
            final receivedBytes = models.fold(0, (s, m) => s + m.receivedBytes);
            final totalMb = (totalBytes / 1000000).round();
            // Round down while downloading (never claim more than we have),
            // but a finished download shows the full total, not "699 of 700".
            final receivedMb = receivedBytes >= totalBytes
                ? totalMb
                : (receivedBytes / 1000000).floor();

            return Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: ScreenBackButton(
                            onPressed: () => context.canPop()
                                ? context.pop()
                                : context.go(AppRoutes.home),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          state is ModelDownloadReady
                              ? 'You are all set'
                              : 'Getting your examiner ready',
                          style: text.headlineMedium,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          state is ModelDownloadReady
                              ? 'Your AI examiner runs on this phone. Mock tests now work offline.'
                              : 'Keep BandUp open on Wi-Fi. This happens only once.',
                          style: text.bodyMedium?.copyWith(
                            fontSize: 14,
                            height: 1.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Center(
                          child: ProgressRing(
                            fraction: fraction,
                            caption: switch (state) {
                              ModelDownloadIdle() => 'Checking…',
                              ModelDownloadLoadingModel() => 'Starting the AI…',
                              _ => '$receivedMb of $totalMb MB',
                            },
                          ),
                        ),
                        if (models.isNotEmpty) ...[
                          const SizedBox(height: 22),
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 6,
                              ),
                              child: Column(
                                children: [
                                  for (final m in models) ModelRow(progress: m),
                                ],
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        if (state is ModelDownloadError)
                          _ErrorNote(message: state.failure.message)
                        else
                          const _TipCard(),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                  child: _BottomButton(state: state),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _BottomButton extends StatelessWidget {
  const _BottomButton({required this.state});

  final ModelDownloadState state;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<ModelDownloadBloc>();
    return switch (state) {
      ModelDownloadReady() => Builder(
        builder: (context) {
          final request = requestOf(context);
          return FilledButton(
            onPressed: () => context.pushReplacement(
              AppRoutes.entryFor(request.scope),
              extra: request,
            ),
            child: Text(
              request.scope == TestScope.full
                  ? 'Start mock test'
                  : 'Start ${request.scope.label.toLowerCase()}',
            ),
          );
        },
      ),
      ModelDownloadError() => FilledButton(
        onPressed: () => bloc.add(const ModelDownloadStarted()),
        child: const Text('Try again'),
      ),
      ModelDownloadDownloading(:final paused) => OutlinedButton(
        onPressed: () => bloc.add(const ModelDownloadPauseToggled()),
        child: Text(paused ? 'Resume download' : 'Pause download'),
      ),
      ModelDownloadIdle() || ModelDownloadLoadingModel() =>
        const OutlinedButton(onPressed: null, child: Text('Please wait…')),
    };
  }
}

/// Amber "Tip while you wait" card.
class _TipCard extends StatelessWidget {
  const _TipCard();

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(fontSize: 13, height: 1.45, color: AppColors.amberInk);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.amberPale,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.lightbulb_outline_rounded,
              size: 18,
              color: AppColors.amberDark,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: style,
                children: const [
                  TextSpan(
                    text: 'Tip while you wait: ',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(
                    text: 'in Part 2, jot 3–4 keywords during your minute, not full sentences.',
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

/// Red note in place of the tip when something went wrong.
class _ErrorNote extends StatelessWidget {
  const _ErrorNote({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.errorSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: AppColors.errorDark,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                height: 1.45,
                color: AppColors.errorDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
