import 'package:equatable/equatable.dart';

import '../../../core/ai/ai_service.dart';
import '../../../exams/exam_module.dart';

/// One "thing to fix next": a bold title and a short explanation.
class Tip extends Equatable {
  const Tip(this.title, this.detail);

  /// May be empty (free-text AI advice).
  final String title;
  final String detail;

  @override
  List<Object?> get props => [title, detail];
}

/// Builds the "3 things to fix next" list. The measured problems come from
/// Dart (always available, exact numbers); the AI adds a vocabulary upgrade
/// and content advice (e.g. a skipped cue-card point) when it has finished.
abstract final class NextSteps {
  static const count = 3;

  static List<Tip> build(
    SpeechMetrics m, {
    SpeakingFeedback? feedback,
    Duration fullTurn = const Duration(minutes: 2),
  }) {
    final measured = measuredTips(m, fullTurn: fullTurn);
    final ai = <Tip>[
      if (feedback?.upgrades.firstOrNull case final u?)
        Tip('Upgrade vocabulary.', '“${u.from}” → “${u.to}”.'),
      for (final text in feedback?.improvements ?? const <String>[])
        _fromText(text),
    ];
    // Most important measured problem first, then AI advice, then the rest.
    final tips = <Tip>[
      ...measured.take(1),
      ...ai.take(2),
      ...measured.skip(1),
      ...ai.skip(2),
    ];
    return tips.take(count).toList();
  }

  /// Problems found in the numbers, most serious first.
  static List<Tip> measuredTips(
    SpeechMetrics m, {
    Duration fullTurn = const Duration(minutes: 2),
  }) {
    final scored = <(double, Tip)>[];
    final fillers = m.fillersPer100Words;
    if (fillers > 3) {
      scored.add((
        fillers / 3,
        Tip(
          'Cut fillers.',
          'Pause silently instead of “um” or “like” '
              '(${m.fillerCount} this time).',
        ),
      ));
    }
    if (m.wordsPerMinute > 0 && m.wordsPerMinute < 100) {
      scored.add((
        100 / m.wordsPerMinute,
        Tip(
          'Keep the words flowing.',
          'You spoke at ${m.wordsPerMinute.round()} words a minute. '
              'Aim for about 120.',
        ),
      ));
    }
    if (m.longPausesPerMinute > 2) {
      scored.add((
        m.longPausesPerMinute / 2,
        Tip(
          'Fewer long pauses.',
          '${m.longPauseCount} pauses over 1.5 seconds. '
              'Use “Let me think…” to keep going.',
        ),
      ));
    }
    final talk = m.speakingTime.inSeconds;
    if (talk > 0 && talk < fullTurn.inSeconds * 0.75) {
      scored.add((
        fullTurn.inSeconds / talk,
        Tip(
          'Use all your time.',
          'You spoke for ${formatDuration(m.speakingTime)}. '
              'Add an example or a short story.',
        ),
      ));
    }
    if (m.totalWords >= 50 && m.wordVariety < 0.67) {
      scored.add((
        0.67 / m.wordVariety,
        const Tip(
          'Vary your words.',
          'Some words came up again and again. Try a synonym.',
        ),
      ));
    }
    scored.sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final (_, tip) in scored) tip];
  }

  /// "Cover every prompt: you skipped why" → bold "Cover every prompt."
  static Tip _fromText(String text) {
    final i = text.indexOf(':');
    if (i > 0 && i <= 40 && i < text.length - 1) {
      return Tip(
        '${text.substring(0, i).trim()}.',
        text.substring(i + 1).trim(),
      );
    }
    return Tip('', text);
  }
}

/// 107 s → "1:47".
String formatDuration(Duration d) =>
    '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
