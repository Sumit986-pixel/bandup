import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/utils/date_format.dart';
import '../../../results/domain/attempt.dart';

/// "Latest estimate 6.0–6.5 / Target 7.0" + bars for the last 5 mocks.
class EstimateCard extends StatelessWidget {
  const EstimateCard({
    super.key,
    required this.attempts,
    required this.targetBand,
    required this.targetLabel,
    this.testDate,
    this.now,
  });

  /// Oldest first, at most 5.
  final List<Attempt> attempts;
  final double targetBand;

  /// e.g. "7.0" or "8.0+".
  final String targetLabel;
  final DateTime? testDate;

  /// For tests; defaults to the current time.
  final DateTime? now;

  static const _slots = 5;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final label = text.bodySmall?.copyWith(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: AppColors.textSecondary,
    );
    TextStyle big(Color color) => TextStyle(
      fontFamily: AppFonts.heading,
      fontSize: 26,
      fontWeight: FontWeight.w700,
      color: color,
    );

    final latest = attempts.isEmpty ? null : attempts.last;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Latest estimate', style: label),
                  const SizedBox(height: 2),
                  Text(
                    latest?.band.toString() ?? '—',
                    style: big(AppColors.textPrimary),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('Target', style: label),
                  const SizedBox(height: 2),
                  Text(targetLabel, style: big(AppColors.primary)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Semantics(
            label: _chartLabel(),
            excludeSemantics: true,
            child: SizedBox(
              height: 56,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 8,
                children: [
                  for (var i = 0; i < _slots; i++) Expanded(child: _bar(i)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _caption(),
            style: text.bodySmall?.copyWith(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  /// Bars fill from the left; empty slots are short grey placeholders.
  /// Newest = indigo, the one before = mid indigo, older = pale (mockup).
  Widget _bar(int slot) {
    final attempt = slot < attempts.length ? attempts[slot] : null;
    final (heightFactor, color) = switch (attempt) {
      null => (0.2, AppColors.track),
      _ when slot == attempts.length - 1 => (
        _heightFor(attempt.band.mid),
        AppColors.primary,
      ),
      _ when slot == attempts.length - 2 => (
        _heightFor(attempt.band.mid),
        AppColors.primaryMuted,
      ),
      _ => (_heightFor(attempt.band.mid), AppColors.primaryBorder),
    };
    return FractionallySizedBox(
      heightFactor: heightFactor,
      alignment: Alignment.bottomCenter,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(6),
        ),
      ),
    );
  }

  /// Band 4 → 0%, band 9 → 100%, never thinner than a sliver.
  static double _heightFor(double band) => ((band - 4) / 5).clamp(0.12, 1.0);

  String _caption() {
    final parts = <String>[
      attempts.isEmpty
          ? 'Take a mock test to see your estimate'
          : 'Last ${attempts.length} ${attempts.length == 1 ? 'mock' : 'mocks'}',
    ];
    final date = testDate;
    if (date != null) {
      final days = daysBetween(now ?? DateTime.now(), date);
      if (days > 1) {
        parts.add('$days days to your test');
      } else if (days == 1) {
        parts.add('Your test is tomorrow');
      } else if (days == 0) {
        parts.add('Your test is today');
      }
    }
    return parts.join(' · ');
  }

  String _chartLabel() => attempts.isEmpty
      ? 'No mock tests yet'
      : 'Last ${attempts.length} mock tests: '
            '${attempts.map((a) => a.band.toString()).join(', ')}';
}
