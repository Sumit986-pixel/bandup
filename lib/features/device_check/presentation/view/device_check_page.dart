import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/size_format.dart';
import '../../domain/device_info.dart';
import '../../domain/device_repository.dart';
import '../../domain/device_requirements.dart';
import '../bloc/device_check_bloc.dart';
import '../widgets/device_card.dart';
import '../widgets/download_card.dart';
import '../widgets/requirement_meter.dart';
import '../widgets/status_pill.dart';

/// Screen 5: Device check. Layout: docs/mockups/05_device_check.png.
class DeviceCheckPage extends StatelessWidget {
  const DeviceCheckPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          DeviceCheckBloc(repository: getIt<DeviceRepository>())
            ..add(const DeviceCheckRequested()),
      child: const DeviceCheckView(),
    );
  }
}

class DeviceCheckView extends StatelessWidget {
  const DeviceCheckView({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final requirements = context.read<DeviceCheckBloc>().requirements;

    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<DeviceCheckBloc, DeviceCheckState>(
          builder: (context, state) {
            final info = switch (state) {
              DeviceCheckPassed(:final info) => info,
              DeviceCheckFailed(:final info) => info,
              DeviceCheckChecking() || DeviceCheckError() => null,
            };

            // Mockup padding: 20px sides, 28px bottom. Scrolls on short screens,
            // otherwise the buttons sit at the bottom like the 390x844 design.
            return LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 36,
                  ),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Transform.translate(
                            offset: const Offset(-10, 0),
                            child: IconButton(
                              onPressed: () => _leave(context),
                              icon: const Icon(Icons.arrow_back, size: 22),
                              tooltip: 'Back',
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text('Device check', style: text.headlineMedium),
                        const SizedBox(height: 6),
                        Text(
                          'The AI examiner runs on your phone. Here is what it needs.',
                          style: text.bodyMedium?.copyWith(
                            fontSize: 14,
                            height: 1.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        _deviceCard(state, info, requirements),
                        const SizedBox(height: 10),
                        _RequirementsCard(
                          info: info,
                          requirements: requirements,
                        ),
                        const SizedBox(height: 10),
                        const DownloadCard(),
                        const Spacer(),
                        const SizedBox(height: 16),
                        _Footer(state: state, requirements: requirements),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _deviceCard(
    DeviceCheckState state,
    DeviceInfo? info,
    DeviceRequirements requirements,
  ) {
    return switch (state) {
      DeviceCheckChecking() => const DeviceCard(
        title: 'Checking your phone…',
        subtitle: 'Reading memory and storage',
      ),
      DeviceCheckError() => const DeviceCard(
        title: "Couldn't read your phone",
        subtitle: 'Try the check again',
        supported: false,
      ),
      DeviceCheckPassed() || DeviceCheckFailed() => () {
        final ok = requirements.osOk(info!);
        return DeviceCard(
          title: info.model,
          subtitle:
              '${info.osName} ${info.osVersion} · ${info.cpuArch} · '
              '${ok ? 'Supported' : 'Not supported'}',
          supported: ok,
        );
      }(),
    };
  }
}

/// RAM, storage and connection (mockup's middle card).
class _RequirementsCard extends StatelessWidget {
  const _RequirementsCard({required this.info, required this.requirements});

  final DeviceInfo? info;
  final DeviceRequirements requirements;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final info = this.info;
    CheckStatus status(bool Function(DeviceInfo) ok) => info == null
        ? CheckStatus.checking
        : (ok(info) ? CheckStatus.pass : CheckStatus.fail);

    final (connectionLabel, connectionColor) = switch (info?.connection) {
      null => ('…', AppColors.textSecondary),
      DeviceConnection.wifi => ('Wi-Fi connected', AppColors.textSecondary),
      DeviceConnection.mobile => ('Mobile data', AppColors.amberDark),
      DeviceConnection.other => ('Connected', AppColors.textSecondary),
      DeviceConnection.offline => ('Offline', AppColors.errorDark),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            RequirementMeter(
              title: 'Memory (RAM)',
              status: status(requirements.ramOk),
              needsMb: requirements.minRamGb * 1024,
              hasMb: info?.totalRamMb,
              needsLabel: 'Needs ${requirements.minRamGb} GB',
              hasLabel: info == null
                  ? '…'
                  : 'Phone has ${formatMb(info.totalRamMb)}',
            ),
            const SizedBox(height: 16),
            RequirementMeter(
              title: 'Free storage',
              status: status(requirements.storageOk),
              needsMb: requirements.requiredStorageMb,
              hasMb: info?.freeStorageMb,
              needsLabel: 'Needs ${formatMb(requirements.requiredStorageMb)}',
              hasLabel: info == null
                  ? '…'
                  : '${formatMb(info.freeStorageMb)} free',
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Connection',
                  style: text.bodyMedium?.copyWith(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  connectionLabel,
                  style: text.bodySmall?.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: connectionColor,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Caption + primary button + "Not now", depending on the result.
class _Footer extends StatelessWidget {
  const _Footer({required this.state, required this.requirements});

  final DeviceCheckState state;
  final DeviceRequirements requirements;

  @override
  Widget build(BuildContext context) {
    void retry() =>
        context.read<DeviceCheckBloc>().add(const DeviceCheckRequested());
    // Forward the test request (full mock or one part) to the download page.
    void download() => context.pushReplacement(
      AppRoutes.modelDownload,
      extra: GoRouterState.of(context).extra,
    );
    final downloadSize = formatMb(requirements.downloadSizeMb);

    final (
      String caption,
      bool captionIsError,
      Widget primary,
      bool showNotNow,
    ) = switch (state) {
      DeviceCheckChecking() => (
        'After this, mock tests work fully offline.',
        false,
        _downloadButton(null),
        true,
      ),
      DeviceCheckPassed(:final info)
          when info.connection == DeviceConnection.offline =>
        (
          "You're offline. Connect to the internet to download.",
          true,
          FilledButton(onPressed: retry, child: const Text('Check again')),
          true,
        ),
      DeviceCheckPassed(:final info)
          when info.connection == DeviceConnection.mobile =>
        (
          'On mobile data this uses $downloadSize. Wi-Fi is recommended.',
          false,
          _downloadButton(download),
          true,
        ),
      DeviceCheckPassed() => (
        'After this, mock tests work fully offline.',
        false,
        _downloadButton(download),
        true,
      ),
      DeviceCheckFailed(reason: DeviceCheckFailureReason.insufficientStorage) => (
        'Free up at least ${formatMb(requirements.requiredStorageMb)}, then check again.',
        true,
        FilledButton(onPressed: retry, child: const Text('Check again')),
        true,
      ),
      DeviceCheckFailed(reason: DeviceCheckFailureReason.insufficientRam) => (
        'The AI examiner needs a phone with at least ${requirements.minRamGb} GB of RAM.',
        true,
        FilledButton(
          onPressed: () => _leave(context),
          child: const Text('Back to home'),
        ),
        false,
      ),
      DeviceCheckFailed(reason: DeviceCheckFailureReason.unsupportedOs) => (
        'The AI examiner needs Android 11 or newer.',
        true,
        FilledButton(
          onPressed: () => _leave(context),
          child: const Text('Back to home'),
        ),
        false,
      ),
      DeviceCheckError(:final failure) => (
        failure.message,
        true,
        FilledButton(onPressed: retry, child: const Text('Check again')),
        true,
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          caption,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontSize: 12,
            height: 1.45,
            color: captionIsError
                ? AppColors.errorDark
                : AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 12),
        primary,
        if (showNotNow) ...[
          const SizedBox(height: 6),
          TextButton(
            onPressed: () => _leave(context),
            child: const Text('Not now'),
          ),
        ],
      ],
    );
  }

  Widget _downloadButton(VoidCallback? onPressed) => FilledButton.icon(
    onPressed: onPressed,
    icon: const Icon(Icons.file_download_outlined),
    label: const Text('Download and continue'),
  );
}

/// Back arrow, "Not now" and "Back to home" all return to Home.
void _leave(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(AppRoutes.home);
  }
}
