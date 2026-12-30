import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Mockup back arrow: 44x44 tap target, 22px icon, nudged 10px left so the
/// arrow lines up with the screen's text.
class ScreenBackButton extends StatelessWidget {
  const ScreenBackButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Transform.translate(
      offset: const Offset(-10, 0),
      child: IconButton(
        onPressed: onPressed,
        icon: const Icon(Icons.arrow_back, size: 22),
        tooltip: 'Back',
        color: AppColors.textPrimary,
        constraints: const BoxConstraints.tightFor(width: 44, height: 44),
        padding: EdgeInsets.zero,
      ),
    );
  }
}
