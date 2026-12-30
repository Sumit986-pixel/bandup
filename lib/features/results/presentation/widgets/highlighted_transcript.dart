import 'package:flutter/material.dart';

import '../../../../core/ai/ai_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../domain/fillers.dart';

/// The answer text with fillers marked amber and phrases the AI suggests
/// upgrading underlined (mockup: "Filler" / "Try a stronger word").
class HighlightedTranscript extends StatelessWidget {
  const HighlightedTranscript({
    super.key,
    required this.text,
    this.upgrades = const [],
  });

  final String text;
  final List<WordUpgrade> upgrades;

  static const _base = TextStyle(
    fontFamily: AppFonts.body,
    fontSize: 14,
    height: 1.65,
    color: AppColors.textBody,
  );

  @override
  Widget build(BuildContext context) {
    return Text.rich(TextSpan(style: _base, children: spans(text, upgrades)));
  }

  /// Non-overlapping marks, in text order.
  static List<InlineSpan> spans(String text, List<WordUpgrade> upgrades) {
    final marks = <({int start, int end, bool filler})>[
      for (final f in Fillers.find(text))
        (start: f.start, end: f.end, filler: true),
    ];
    final lower = text.toLowerCase();
    for (final u in upgrades) {
      final i = lower.indexOf(u.from.toLowerCase());
      if (i >= 0) marks.add((start: i, end: i + u.from.length, filler: false));
    }
    marks.sort((a, b) => a.start.compareTo(b.start));

    final out = <InlineSpan>[];
    var pos = 0;
    for (final m in marks) {
      if (m.start < pos) continue; // overlaps an earlier mark
      if (m.start > pos) out.add(TextSpan(text: text.substring(pos, m.start)));
      final word = text.substring(m.start, m.end);
      out.add(
        m.filler
            ? TextSpan(
                text: word,
                style: const TextStyle(
                  backgroundColor: AppColors.amberSoft,
                  color: AppColors.amberInk,
                ),
              )
            : TextSpan(
                text: word,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                  decoration: TextDecoration.underline,
                  decorationStyle: TextDecorationStyle.dotted,
                  decorationColor: AppColors.primaryDark,
                ),
              ),
      );
      pos = m.end;
    }
    if (pos < text.length) out.add(TextSpan(text: text.substring(pos)));
    return out;
  }
}

/// "■ Filler   — Try a stronger word" (the second only when there are
/// underlined suggestions).
class TranscriptLegend extends StatelessWidget {
  const TranscriptLegend({super.key, this.showUpgrades = false});

  final bool showUpgrades;

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 11,
      color: AppColors.textSecondary,
    );
    Widget swatch(double h) => Container(
      width: 10,
      height: h,
      decoration: BoxDecoration(
        color: h > 2 ? AppColors.amberSoft : AppColors.primaryDark,
        borderRadius: BorderRadius.circular(3),
      ),
    );
    return Row(
      spacing: 12,
      children: [
        Row(
          spacing: 5,
          children: [
            swatch(10),
            const Text('Filler', style: style),
          ],
        ),
        if (showUpgrades)
          Row(
            spacing: 5,
            children: [
              swatch(2),
              const Text('Try a stronger word', style: style),
            ],
          ),
      ],
    );
  }
}
