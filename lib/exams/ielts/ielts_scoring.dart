import '../exam_module.dart';

/// IELTS Speaking band ranges from [SpeechMetrics], in plain Dart.
///
/// These are heuristics, not the official marking: they map what the phone
/// can measure (pace, fillers, pauses, word variety, sentence complexity) to
/// the public band descriptors. That is why every criterion is a RANGE and
/// why the ranges are capped at 8.0: a phone cannot justify a band 9.
///
/// Whisper gets ~1 word in 10 wrong (measured: ~93% word accuracy), which
/// hurts grammar most, so grammar gets a wider, lenient range.
abstract final class IeltsScoring {
  static const fluency = 'Fluency & Coherence';
  static const lexical = 'Lexical Resource';
  static const grammar = 'Grammar Range & Accuracy';
  static const pronunciation = 'Pronunciation';

  static const minBand = 3.0;
  static const maxBand = 8.0;

  /// Below this, a sustained answer can't be judged: bands are capped.
  static const shortAnswerWords = 60;

  static BandReport score(SpeechMetrics m) {
    final short = m.totalWords < shortAnswerWords;

    final fluencyPoint = _fluencyPoint(m, short: short);
    final lexicalPoint = _lexicalPoint(m, short: short);
    final grammarPoint = _grammarPoint(m, short: short);
    // No acoustic pronunciation model on the phone: estimate it from how
    // fluent and varied the speech was, with a wide range, shown in amber.
    final pronunciationPoint = _clampPoint(
      roundToHalf((fluencyPoint + lexicalPoint) / 2),
    );

    final criteria = [
      CriterionBand(
        name: fluency,
        shortName: 'Fluency',
        range: _range(fluencyPoint, 0.5),
      ),
      CriterionBand(
        name: lexical,
        shortName: 'Vocabulary',
        range: _range(lexicalPoint, 0.5),
      ),
      CriterionBand(
        name: grammar,
        shortName: 'Grammar',
        range: _range(grammarPoint, 1.0),
      ),
      CriterionBand(
        name: pronunciation,
        shortName: 'Pronunciation',
        range: _range(pronunciationPoint - 0.5, 1.0),
        isEstimate: true,
      ),
    ];
    return BandReport(overall: overall(criteria), criteria: criteria);
  }

  /// IELTS overall = mean of the four criteria, rounded to the nearest half
  /// band (.25 and .75 round up). Applied to both ends of the range.
  static BandRange overall(List<CriterionBand> criteria) {
    double mean(double Function(BandRange r) pick) =>
        criteria.map((c) => pick(c.range)).reduce((a, b) => a + b) /
        criteria.length;
    final lo = roundToHalf(mean((r) => r.min));
    var hi = roundToHalf(mean((r) => r.max));
    if (hi <= lo) hi = lo + 0.5;
    return BandRange(lo, hi > maxBand ? maxBand : hi);
  }

  /// 6.25 → 6.5, 6.75 → 7.0, 6.2 → 6.0.
  static double roundToHalf(double x) => (x * 2).round() / 2;

  // Pace bands roughly follow research on L2 speech rate: under ~90 wpm is
  // hesitant, 120–150 wpm is natural conversational English.
  static double _fluencyPoint(SpeechMetrics m, {required bool short}) {
    final wpm = m.wordsPerMinute;
    var p = switch (wpm) {
      < 60 => 4.0,
      < 80 => 4.5,
      < 95 => 5.0,
      < 110 => 5.5,
      < 125 => 6.0,
      < 140 => 6.5,
      _ => 7.0,
    };
    // Hesitation lowers fluency; fillers and pauses together cost at most
    // one band. (No bonus for zero fillers: Whisper drops many of them, so
    // "none heard" does not mean none said; eval: ~70% heard.)
    var penalty = 0.0;
    final fillers = m.fillersPer100Words;
    if (fillers > 8) {
      penalty += 1.0;
    } else if (fillers > 5) {
      penalty += 0.5;
    }
    final pauses = m.longPausesPerMinute;
    if (pauses > 4) {
      penalty += 1.0;
    } else if (pauses > 2) {
      penalty += 0.5;
    }
    p -= penalty > 1.0 ? 1.0 : penalty;
    if (short && p > 5.0) p = 5.0;
    return _clampPoint(p);
  }

  // Moving-average TTR over 50-word windows. Calibrated on the scripted
  // eval answers (eval/tests): band ~5 ≈ 0.76, ~6 ≈ 0.81, ~6.5 ≈ 0.85,
  // ~7.5 ≈ 0.87 with many long words. The first thresholds (0.79+ = 7.5)
  // put every level at 7.0–8.0.
  static double _lexicalPoint(SpeechMetrics m, {required bool short}) {
    var p = switch (m.wordVariety) {
      < 0.72 => 4.5,
      < 0.77 => 5.0,
      < 0.80 => 5.5,
      < 0.83 => 6.0,
      < 0.855 => 6.5,
      < 0.88 => 7.0,
      _ => 7.5,
    };
    if (m.longWordRatio > 0.20) {
      p += 0.5;
    } else if (m.longWordRatio < 0.10) {
      p -= 0.5;
    }
    if (short && p > 5.5) p = 5.5;
    return _clampPoint(p);
  }

  // Clause length tracked level best in the eval scripts, and (unlike
  // sentence length) reads the same on Whisper's comma-heavy text as on the
  // script. Script → Whisper: band 5 ≈ 6.5→7.0 words, 5.5 ≈ 10.1→11.5,
  // 6 ≈ 9.2→9.4, 6.5 ≈ 11.5→12.7, 7.5 ≈ 13.4→16.1. Linking words barely
  // varied (2–3 per 100 at every level), so they only guard against long
  // run-on "and … and …" clauses.
  static double _grammarPoint(SpeechMetrics m, {required bool short}) {
    var p = switch (m.meanClauseWords) {
      <= 0 => 5.0,
      < 5.5 => 4.5,
      < 8 => 5.0,
      < 10.5 => 5.5,
      < 12 => 6.0,
      < 14 => 6.5,
      _ => 7.0,
    };
    if (m.complexClauseRate < 1.5 && p > 5.0) p -= 0.5;
    if (short && p > 5.5) p = 5.5;
    return _clampPoint(p);
  }

  /// Keeps a point estimate inside the scale, leaving room for the range.
  static double _clampPoint(double p) => p < minBand
      ? minBand
      : p > maxBand - 0.5
      ? maxBand - 0.5
      : p;

  static BandRange _range(double from, double width) {
    final lo = from < minBand ? minBand : from;
    final hi = lo + width > maxBand ? maxBand : lo + width;
    return BandRange(lo, hi);
  }
}
