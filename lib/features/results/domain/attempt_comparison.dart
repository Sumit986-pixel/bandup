import 'package:equatable/equatable.dart';

import 'attempt.dart';
import 'next_steps.dart';

enum MetricChange { better, same, worse }

class CompareRow extends Equatable {
  const CompareRow(this.label, this.before, this.after, this.change);

  final String label;
  final String before;
  final String after;
  final MetricChange change;

  @override
  List<Object?> get props => [label, before, after, change];
}

/// "Attempt 1 vs Attempt 2" for Part 2, plus a one-line verdict.
class AttemptComparison extends Equatable {
  const AttemptComparison({
    required this.rows,
    required this.message,
    required this.improved,
  });

  final List<CompareRow> rows;
  final String message;

  /// Fluency went up (or other numbers did, with fluency unchanged).
  final bool improved;

  /// Null if either attempt has no Part 2 numbers.
  static AttemptComparison? of(Attempt before, Attempt after) {
    final a = before.part2, b = after.part2;
    if (a == null || b == null) return null;

    MetricChange cmp(num x, num y, {bool higherIsBetter = true}) => x == y
        ? MetricChange.same
        : (y > x) == higherIsBetter
        ? MetricChange.better
        : MetricChange.worse;

    final fluency = cmp(a.fluency.mid, b.fluency.mid);
    final pace = cmp(a.wordsPerMinute, b.wordsPerMinute);
    final fillers = cmp(a.fillers, b.fillers, higherIsBetter: false);
    final pauses = cmp(a.longPauses, b.longPauses, higherIsBetter: false);
    final talk = cmp(a.talkTime.inSeconds, b.talkTime.inSeconds);

    final rows = [
      CompareRow('Fluency', '${a.fluency}', '${b.fluency}', fluency),
      CompareRow(
        'Words/min',
        '${a.wordsPerMinute}',
        '${b.wordsPerMinute}',
        pace,
      ),
      CompareRow('Fillers', '${a.fillers}', '${b.fillers}', fillers),
      CompareRow('Long pauses', '${a.longPauses}', '${b.longPauses}', pauses),
      CompareRow(
        'Talk time',
        formatDuration(a.talkTime),
        formatDuration(b.talkTime),
        talk,
      ),
    ];

    final reasons = [
      if (fillers == MetricChange.better) 'fewer fillers',
      if (pace == MetricChange.better || pauses == MetricChange.better)
        'a smoother pace',
      if (talk == MetricChange.better) 'a longer answer',
    ];
    final why = reasons.isEmpty ? '' : _capitalise(_join(reasons));

    final diff = b.fluency.mid - a.fluency.mid;
    final (message, improved) = switch (fluency) {
      MetricChange.better => (
        reasons.isEmpty
            ? 'Nice. Fluency moved up ${_bands(diff)}.'
            : 'Nice. $why moved fluency up ${_bands(diff)}.',
        true,
      ),
      MetricChange.same when reasons.isNotEmpty => (
        'Good progress: ${_join(reasons)}. Keep it up to move the band.',
        true,
      ),
      MetricChange.same => (
        'About the same as last time. Pick one tip and focus on it.',
        false,
      ),
      MetricChange.worse => (
        'Fluency dipped this time. Try fewer fillers and a steady pace.',
        false,
      ),
    };
    return AttemptComparison(rows: rows, message: message, improved: improved);
  }

  static String _bands(double diff) =>
      diff == 0.5 ? 'half a band' : '${diff.toStringAsFixed(1)} bands';

  static String _join(List<String> items) => items.length == 1
      ? items.single
      : '${items.sublist(0, items.length - 1).join(', ')} and ${items.last}';

  static String _capitalise(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  @override
  List<Object?> get props => [rows, message, improved];
}
