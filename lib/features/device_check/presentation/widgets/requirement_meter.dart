import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import 'status_pill.dart';

/// "Memory (RAM)" / "Free storage" block: title + pill, 8px bar, two captions.
///
/// Bar (from the mockup): light track = what the phone has, dark fill = the
/// share of it the app needs. On fail the track turns red and the fill shows
/// how much of the requirement the phone has.
class RequirementMeter extends StatelessWidget {
  const RequirementMeter({
    super.key,
    required this.title,
    required this.status,
    required this.needsLabel,
    required this.hasLabel,
    required this.needsMb,
    this.hasMb,
  });

  final String title;
  final CheckStatus status;
  final String needsLabel;
  final String hasLabel;
  final int needsMb;

  /// Null while checking.
  final int? hasMb;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final caption = text.bodySmall?.copyWith(
      fontSize: 12,
      color: AppColors.textSecondary,
    );

    final has = hasMb;
    final (track, fill, fraction) = switch (status) {
      CheckStatus.checking => (AppColors.track, AppColors.track, 0.0),
      CheckStatus.pass => (
        AppColors.successTrack,
        AppColors.success,
        has == null || has == 0 ? 0.0 : needsMb / has,
      ),
      CheckStatus.fail => (
        AppColors.errorTrack,
        AppColors.errorDark,
        has == null ? 0.0 : has / needsMb,
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: text.bodyMedium?.copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            StatusPill(status: status),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 8,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: track),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: fraction.clamp(0.0, 1.0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: fill,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(needsLabel, style: caption),
            Text(hasLabel, style: caption),
          ],
        ),
      ],
    );
  }
}
