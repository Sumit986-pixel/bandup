import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../bloc/model_download_bloc.dart';

/// "Speech recognition   77 MB · Ready" with a 6px bar under it.
class ModelRow extends StatelessWidget {
  const ModelRow({super.key, required this.progress});

  final ModelProgress progress;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final done = progress.status == ModelStatus.done;
    final sizeMb = progress.spec.sizeMb;
    final status = switch (progress.status) {
      ModelStatus.done => '$sizeMb MB · Ready',
      ModelStatus.verifying => 'Checking…',
      ModelStatus.downloading || ModelStatus.waiting
          when progress.receivedBytes > 0 =>
        '${(progress.receivedBytes / 1000000).floor()} / $sizeMb MB',
      ModelStatus.downloading => 'Starting…',
      ModelStatus.waiting => '$sizeMb MB · Waiting',
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: done ? AppColors.successSoft : AppColors.primarySoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              done ? Icons.check_rounded : Icons.file_download_outlined,
              size: 18,
              color: done ? AppColors.success : AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        progress.spec.label,
                        style: text.bodyMedium?.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      status,
                      style: text.bodySmall?.copyWith(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: progress.fraction,
                    minHeight: 6,
                    backgroundColor: AppColors.track,
                    color: done ? AppColors.success : AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
