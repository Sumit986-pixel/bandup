import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/band_up_logo.dart';

/// Page 1: logo, hero illustration, headline and three benefits.
class WelcomeView extends StatelessWidget {
  const WelcomeView({super.key, required this.onSkip});

  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const BandUpLogo(),
              TextButton(
                onPressed: onSkip,
                style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                child: const Text('Skip'),
              ),
            ],
          ),
          const SizedBox(height: 28),
          const _Hero(),
          const SizedBox(height: 28),
          Text(
            'Practise IELTS Speaking with a private AI examiner',
            style: text.headlineMedium?.copyWith(
              fontSize: 30,
              height: 1.12,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Full mock interviews and instant band feedback, running entirely on your phone.',
            style: text.bodyMedium?.copyWith(
              fontSize: 15,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 22),
          const _Benefit(
            icon: Icons.card_giftcard_outlined,
            title: 'Free and unlimited.',
            detail: 'No paywall on feedback.',
          ),
          const SizedBox(height: 14),
          const _Benefit(
            icon: Icons.smartphone_outlined,
            title: 'Works offline.',
            detail: 'AI runs on your device.',
          ),
          const SizedBox(height: 14),
          const _Benefit(
            icon: Icons.shield_outlined,
            title: 'Private by design.',
            detail: 'Your voice never leaves the phone.',
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }
}

/// 250px indigo card: rings, mic disc and three floating chips.
class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget ring(double size, double alpha) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: alpha),
          width: 1.5,
        ),
      ),
    );
    Widget chip(String label, Color bg, FontWeight weight) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: text.bodySmall?.copyWith(
          fontSize: 12,
          fontWeight: weight,
          color: AppColors.textPrimary,
        ),
      ),
    );

    return ExcludeSemantics(
      child: Container(
        height: 250,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.hardEdge,
          children: [
            OverflowBox(maxWidth: 300, maxHeight: 300, child: ring(300, 0.14)),
            ring(210, 0.22),
            Container(
              width: 104,
              height: 104,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.mic_none_rounded,
                size: 44,
                color: AppColors.primary,
              ),
            ),
            Positioned(
              top: 34,
              left: 26,
              child: chip('Fluency 6.5–7.0', Colors.white, FontWeight.w600),
            ),
            Positioned(
              bottom: 34,
              right: 22,
              child: chip(
                'Band 6.5–7.0',
                AppColors.amberBright,
                FontWeight.w700,
              ),
            ),
            Positioned(
              bottom: 44,
              left: 30,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.wifi_off_rounded,
                      size: 12,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Offline',
                      style: text.bodySmall?.copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Icon tile + bold lead-in + grey detail.
class _Benefit extends StatelessWidget {
  const _Benefit({
    required this.icon,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(fontSize: 14, height: 1.35);
    return Row(
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 18, color: AppColors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text.rich(
            TextSpan(
              style: style,
              children: [
                TextSpan(
                  text: '$title ',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(
                  text: detail,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
