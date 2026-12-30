import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Mockup bottom bar: 72px, white, 1px top border, 4 equal items.
class HomeNavBar extends StatelessWidget {
  const HomeNavBar({super.key, required this.selected, required this.onTap});

  final int selected;
  final ValueChanged<int> onTap;

  static const _items = [
    (Icons.home_outlined, 'Home'),
    (Icons.mic_none_rounded, 'Practice'),
    (Icons.show_chart_rounded, 'Progress'),
    (Icons.menu_book_outlined, 'Learn'),
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.track)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 72,
          child: Row(
            children: [
              for (final (i, (icon, label)) in _items.indexed)
                Expanded(
                  child: Semantics(
                    selected: i == selected,
                    button: true,
                    child: InkWell(
                      onTap: () => onTap(i),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 4,
                        children: [
                          Icon(
                            icon,
                            size: 22,
                            color: i == selected
                                ? AppColors.primary
                                : AppColors.textSecondary,
                          ),
                          Text(
                            label,
                            style: text.bodySmall?.copyWith(
                              fontSize: 11,
                              fontWeight: i == selected
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: i == selected
                                  ? AppColors.primary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
