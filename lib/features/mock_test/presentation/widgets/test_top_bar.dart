import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// X (end test) · centred title · optional "On-device" badge.
class TestTopBar extends StatelessWidget {
  const TestTopBar({
    super.key,
    required this.title,
    required this.onClose,
    this.showOnDevice = false,
  });

  final String title;
  final VoidCallback onClose;
  final bool showOnDevice;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
      fontSize: 13,
      fontWeight: FontWeight.w600,
      color: AppColors.primaryBorder,
    );
    return SizedBox(
      height: 44,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Transform.translate(
              offset: const Offset(-10, 0),
              child: IconButton(
                onPressed: onClose,
                icon: const Icon(Icons.close, size: 22),
                color: Colors.white,
                tooltip: 'End test',
              ),
            ),
          ),
          Text(title, style: style),
          if (showOnDevice)
            Align(
              alignment: Alignment.centerRight,
              child: Semantics(
                label: 'AI runs on this device',
                excludeSemantics: true,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.shield_outlined,
                      size: 14,
                      color: AppColors.primaryBorder,
                    ),
                    const SizedBox(width: 5),
                    Text('On-device', style: style?.copyWith(fontSize: 12)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Six 4px segments: done = light indigo, current = white, later = dim.
class QuestionProgress extends StatelessWidget {
  const QuestionProgress({super.key, required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: 4,
      children: [
        for (var i = 0; i < count; i++)
          Expanded(
            child: Container(
              height: 4,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                color: i < index
                    ? AppColors.testProgressDone
                    : i == index
                    ? Colors.white
                    : AppColors.testSurface,
              ),
            ),
          ),
      ],
    );
  }
}

/// Asks before throwing away a test in progress.
Future<bool> confirmEndTest(BuildContext context) async {
  final end = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('End this mock test?'),
      content: const Text('Your answers so far will not be scored.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Keep going'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('End test'),
        ),
      ],
    ),
  );
  return end ?? false;
}
