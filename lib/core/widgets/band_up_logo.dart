import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_fonts.dart';

/// Indigo tile with three rising bars + "BandUp" wordmark (Welcome header).
class BandUpLogo extends StatelessWidget {
  const BandUpLogo({super.key});

  @override
  Widget build(BuildContext context) {
    Widget bar(double height, Color color) => Container(
      width: 4,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(2),
      ),
    );

    return Semantics(
      label: 'BandUp',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 32,
            padding: const EdgeInsets.only(bottom: 8),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              spacing: 3,
              children: [
                bar(7, AppColors.primaryBorder),
                bar(11, AppColors.primaryPale),
                bar(16, Colors.white),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ExcludeSemantics(
            child: Text(
              'BandUp',
              style: const TextStyle(
                fontFamily: AppFonts.heading,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
