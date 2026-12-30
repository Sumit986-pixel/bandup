import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Top card: phone icon tile, model name, "Android 14 · arm64 · Supported", mark.
class DeviceCard extends StatelessWidget {
  const DeviceCard({
    super.key,
    required this.title,
    required this.subtitle,
    this.supported,
  });

  final String title;
  final String subtitle;

  /// true = green tick, false = red cross, null = spinner (checking).
  final bool? supported;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.smartphone_outlined,
                size: 20,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: text.bodyMedium?.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: text.bodySmall?.copyWith(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            switch (supported) {
              null => const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              true => const Icon(
                Icons.check_circle_outline,
                size: 22,
                color: AppColors.success,
                semanticLabel: 'Supported',
              ),
              false => const Icon(
                Icons.cancel_outlined,
                size: 22,
                color: AppColors.errorDark,
                semanticLabel: 'Not supported',
              ),
            },
          ],
        ),
      ),
    );
  }
}
