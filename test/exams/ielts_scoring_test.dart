import 'package:band_up/exams/exam_module.dart';
import 'package:band_up/exams/ielts/ielts_module.dart';
import 'package:band_up/exams/ielts/ielts_scoring.dart';
import 'package:flutter_test/flutter_test.dart';

SpeechMetrics _metrics({
  int words = 250,
  double wpm = 128,
  int fillers = 5,
  int pauses = 2,
  double variety = 0.84,
  double longWords = 0.12,
  double complex = 4.5,
  double clause = 11,
}) => SpeechMetrics(
  speakingTime: const Duration(minutes: 2),
  totalWords: words,
  wordsPerMinute: wpm,
  fillerCount: fillers,
  longPauseCount: pauses,
  wordVariety: variety,
  longWordRatio: longWords,
  complexClauseRate: complex,
  meanClauseWords: clause,
);

BandRange _criterion(BandReport r, String name) =>
    r.criteria.firstWhere((c) => c.name == name).range;

void main() {
  test('a solid answer: ranges per criterion and IELTS overall rounding', () {
    final r = const IeltsModule().score(_metrics());
    expect(_criterion(r, IeltsScoring.fluency), const BandRange(6.5, 7.0));
    expect(_criterion(r, IeltsScoring.lexical), const BandRange(6.5, 7.0));
    // Grammar: wider, lenient range (Whisper mistakes hurt grammar most).
    expect(_criterion(r, IeltsScoring.grammar), const BandRange(6.0, 7.0));
    final pron = r.criteria.last;
    expect(pron.isEstimate, isTrue);
    expect(pron.range, const BandRange(6.0, 7.0));
    // mins 6.5, 6.5, 6.0, 6.0 → 6.25 → 6.5; maxes all 7.0.
    expect(r.overall, const BandRange(6.5, 7.0));
  });

  test('criteria follow the exam module order', () {
    final r = const IeltsModule().score(_metrics());
    expect(r.criteria.map((c) => c.name), const IeltsModule().criteria);
  });

  test('many fillers lower fluency', () {
    final r = IeltsScoring.score(_metrics(fillers: 25)); // 10 per 100 words
    expect(_criterion(r, IeltsScoring.fluency), const BandRange(5.5, 6.0));
  });

  test('frequent long pauses lower fluency', () {
    final r = IeltsScoring.score(_metrics(pauses: 10)); // 5 per minute
    expect(_criterion(r, IeltsScoring.fluency).min, 5.5);
  });

  test('very short answers are capped', () {
    final r = IeltsScoring.score(_metrics(words: 40, variety: 0.9));
    expect(_criterion(r, IeltsScoring.fluency).max, lessThanOrEqualTo(5.5));
    expect(_criterion(r, IeltsScoring.lexical).max, lessThanOrEqualTo(6.0));
  });

  test('never above 8.0 or below 3.0, always a real range', () {
    for (final m in [
      _metrics(
        wpm: 400,
        fillers: 0,
        pauses: 0,
        variety: 1,
        longWords: 0.5,
        complex: 20,
      ),
      _metrics(
        wpm: 10,
        fillers: 200,
        pauses: 60,
        variety: 0.1,
        longWords: 0,
        complex: 0,
        clause: 3,
      ),
    ]) {
      final r = IeltsScoring.score(m);
      for (final range in [r.overall, ...r.criteria.map((c) => c.range)]) {
        expect(range.min, greaterThanOrEqualTo(IeltsScoring.minBand));
        expect(range.max, lessThanOrEqualTo(IeltsScoring.maxBand));
        expect(range.max, greaterThan(range.min));
      }
    }
  });

  test('roundToHalf uses IELTS rounding', () {
    expect(IeltsScoring.roundToHalf(6.25), 6.5);
    expect(IeltsScoring.roundToHalf(6.75), 7.0);
    expect(IeltsScoring.roundToHalf(6.2), 6.0);
  });
}
