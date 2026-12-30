import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

enum CheckStatus { checking, pass, fail }

/// Small rounded "Pass" / "Fail" label (mockup: 12px/700, 3x8 padding).
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.status});

  final CheckStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, fg, bg) = switch (status) {
      CheckStatus.checking => (
        'Checking',
        AppColors.textSecondary,
        AppColors.track,
      ),
      CheckStatus.pass => ('Pass', AppColors.success, AppColors.successSoft),
      CheckStatus.fail => ('Fail', AppColors.errorDark, AppColors.errorSoft),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(fontSize: 12, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
