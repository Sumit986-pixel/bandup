import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Row of equal-width band buttons: 6.0 6.5 7.0 7.5 8.0+ (last gets "+").
class BandSelector extends StatelessWidget {
  const BandSelector({
    super.key,
    required this.bands,
    required this.selected,
    required this.onSelected,
  });

  final List<double> bands;
  final double selected;
  final ValueChanged<double> onSelected;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(fontSize: 14, fontWeight: FontWeight.w600);

    return Row(
      spacing: 8,
      children: [
        for (final (i, band) in bands.indexed)
          Expanded(
            child: _BandButton(
              label:
                  band.toStringAsFixed(1) + (i == bands.length - 1 ? '+' : ''),
              selected: band == selected,
              style: style,
              onTap: () => onSelected(band),
            ),
          ),
      ],
    );
  }
}

class _BandButton extends StatelessWidget {
  const _BandButton({
    required this.label,
    required this.selected,
    required this.style,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final TextStyle? style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(12);
    return Semantics(
      button: true,
      selected: selected,
      label: 'Target band $label',
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.primary : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected ? AppColors.primary : AppColors.border,
            width: 1.5,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: SizedBox(
            height: 44,
            child: Center(
              child: Text(
                label,
                style: style?.copyWith(
                  color: selected ? Colors.white : AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
