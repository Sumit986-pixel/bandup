import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// 132px examiner disc with six voice bars; the bars move while speaking.
class ExaminerAvatar extends StatefulWidget {
  const ExaminerAvatar({super.key, required this.speaking});

  final bool speaking;

  @override
  State<ExaminerAvatar> createState() => _ExaminerAvatarState();
}

class _ExaminerAvatarState extends State<ExaminerAvatar>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  /// Resting heights from the mockup.
  static const _heights = [14.0, 28.0, 40.0, 22.0, 32.0, 12.0];

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(ExaminerAvatar old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.speaking) {
      _controller.repeat();
    } else {
      _controller
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.speaking ? 'Examiner is speaking' : 'Examiner',
      excludeSemantics: true,
      child: Column(
        children: [
          Container(
            width: 132,
            height: 132,
            decoration: const BoxDecoration(
              color: AppColors.testSurface,
              shape: BoxShape.circle,
            ),
            padding: const EdgeInsets.all(14),
            child: Container(
              decoration: const BoxDecoration(
                color: AppColors.testSurfaceHigh,
                shape: BoxShape.circle,
              ),
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 4,
                  children: [
                    for (final (i, h) in _heights.indexed)
                      Container(
                        width: 5,
                        height: widget.speaking
                            ? 10 +
                                  30 *
                                      (0.5 +
                                          0.5 *
                                              math.sin(
                                                (_controller.value * 2 +
                                                        i * 0.35) *
                                                    math.pi,
                                              ))
                            : h,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            widget.speaking ? 'Examiner is speaking…' : 'Examiner',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.primaryBorder,
            ),
          ),
        ],
      ),
    );
  }
}
