import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Tappable field that looks like the mockup's inputs, with a trailing icon
/// (calendar / chevron). Opens a picker instead of the keyboard.
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.value,
    required this.hint,
    required this.icon,
    required this.onTap,
    required this.semanticLabel,
  });

  /// Null shows [hint] in grey.
  final String? value;
  final String hint;
  final IconData icon;
  final VoidCallback onTap;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    final style = Theme.of(context).textTheme.bodyMedium?.copyWith(
      fontSize: 15,
      color: value == null ? AppColors.textSecondary : AppColors.textPrimary,
    );

    return Semantics(
      button: true,
      label: '$semanticLabel, ${value ?? 'not set'}',
      excludeSemantics: true,
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: const BorderSide(color: AppColors.border, width: 1.5),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: SizedBox(
            height: 50,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Expanded(child: Text(value ?? hint, style: style)),
                  Icon(icon, size: 20, color: AppColors.textSecondary),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
