import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/utils/size_format.dart';
import '../../../../core/widgets/legal_links.dart';
import '../../../../core/widgets/screen_back_button.dart';
import '../../../mock_test/domain/recording_store.dart';
import '../../../model_download/domain/model_repository.dart';
import '../../../profile/domain/profile_repository.dart';
import '../../../results/domain/attempt_repository.dart';
import '../bloc/data_controls_bloc.dart';

/// "Your data": everything BandUp stores is on this phone; delete any of it.
class DataControlsPage extends StatelessWidget {
  const DataControlsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => DataControlsBloc(
        models: getIt<ModelRepository>(),
        attempts: getIt<AttemptRepository>(),
        recordings: getIt<RecordingStore>(),
        profiles: getIt<ProfileRepository>(),
      )..add(const DataControlsStarted()),
      child: const DataControlsView(),
    );
  }
}

class DataControlsView extends StatelessWidget {
  const DataControlsView({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocListener<DataControlsBloc, DataControlsState>(
      listenWhen: (a, b) => b.message != null && a.message != b.message,
      listener: (context, state) {
        if (state.deletedEverything) {
          context.go(AppRoutes.welcome);
          return;
        }
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(state.message!)));
      },
      child: Scaffold(
        body: SafeArea(
          child: BlocBuilder<DataControlsBloc, DataControlsState>(
            builder: (context, state) => ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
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
                  'Your data',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 6),
                const Text(
                  'Everything BandUp keeps is stored on this phone. Your '
                  'voice is never uploaded. Delete any of it here.',
                  style: _muted,
                ),
                const SizedBox(height: 20),
                if (state.status == DataStatus.loading)
                  const Center(child: CircularProgressIndicator())
                else ...[
                  _DataCard(
                    icon: Icons.memory_rounded,
                    title: 'AI models',
                    size: state.modelBytes == 0
                        ? 'Not downloaded'
                        : _bytes(state.modelBytes),
                    detail:
                        'The examiner, speech-to-text and voice. Needed for '
                        'tests; they download again before your next test.',
                    item: DataItem.models,
                    enabled: state.modelBytes > 0,
                    working: state.working,
                  ),
                  _DataCard(
                    icon: Icons.history_rounded,
                    title: 'Test history',
                    size: switch (state.attemptCount) {
                      0 => 'No tests yet',
                      1 => '1 test',
                      final n => '$n tests',
                    },
                    detail:
                        'Your band estimates and Part 2 numbers (Progress '
                        'and Home). Transcripts are not saved.',
                    item: DataItem.history,
                    enabled: state.attemptCount > 0,
                    working: state.working,
                  ),
                  _DataCard(
                    icon: Icons.mic_none_rounded,
                    title: 'Recordings',
                    size: state.recordingBytes == 0
                        ? 'None'
                        : _bytes(state.recordingBytes),
                    detail:
                        'Your recorded answers from the last test. Deleted '
                        'automatically when BandUp restarts.',
                    item: DataItem.recordings,
                    enabled: state.recordingBytes > 0,
                    working: state.working,
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: state.working != null
                        ? null
                        : () => _confirmAndDelete(context, DataItem.everything),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.errorTrack),
                    ),
                    icon: state.working == DataItem.everything
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.delete_forever_outlined),
                    label: const Text('Delete everything and start over'),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Anonymous usage stats and crash reports (Firebase) never '
                    'include your recordings or transcripts.',
                    style: _small,
                  ),
                  const SizedBox(height: 8),
                  const LegalLinks(
                    links: [
                      LegalLink.privacy,
                      LegalLink.terms,
                      LegalLink.licences,
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DataCard extends StatelessWidget {
  const _DataCard({
    required this.icon,
    required this.title,
    required this.size,
    required this.detail,
    required this.item,
    required this.enabled,
    required this.working,
  });

  final IconData icon;
  final String title;
  final String size;
  final String detail;
  final DataItem item;
  final bool enabled;
  final DataItem? working;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.primary, size: 22),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 3,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: AppFonts.body,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  size,
                  style: const TextStyle(
                    fontFamily: AppFonts.heading,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryDark,
                  ),
                ),
                Text(detail, style: _small),
              ],
            ),
          ),
          working == item
              ? const Padding(
                  padding: EdgeInsets.all(10),
                  child: SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : TextButton(
                  onPressed: enabled && working == null
                      ? () => _confirmAndDelete(context, item)
                      : null,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.error,
                    // The theme's full-width minimum can't fit in a Row.
                    minimumSize: const Size(64, 44),
                  ),
                  child: const Text('Delete'),
                ),
        ],
      ),
    );
  }
}

Future<void> _confirmAndDelete(BuildContext context, DataItem item) async {
  final (title, body) = switch (item) {
    DataItem.models => (
      'Delete the AI models?',
      'Frees the space now. Before your next test BandUp downloads them '
          'again (about 700 MB, use Wi-Fi).',
    ),
    DataItem.history => (
      'Delete your test history?',
      'Your estimates, chart and Progress will be empty. This cannot be '
          'undone.',
    ),
    DataItem.recordings => (
      'Delete your recordings?',
      'The play button on the last feedback will stop working.',
    ),
    DataItem.everything => (
      'Delete everything?',
      'Your profile, history, recordings and the AI models are removed and '
          'BandUp starts again from the welcome screen. This cannot be undone.',
    ),
  };
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (ok == true && context.mounted) {
    context.read<DataControlsBloc>().add(DataDeleteRequested(item));
  }
}

/// Decimal MB, like the download screen ("700 MB").
String _bytes(int bytes) => bytes < 1000000
    ? '${(bytes / 1000).ceil()} KB'
    : formatMb((bytes / 1000000).round());

const _muted = TextStyle(
  fontFamily: AppFonts.body,
  fontSize: 14,
  height: 1.5,
  color: AppColors.textSecondary,
);

const _small = TextStyle(
  fontFamily: AppFonts.body,
  fontSize: 12,
  height: 1.45,
  color: AppColors.textSecondary,
);
