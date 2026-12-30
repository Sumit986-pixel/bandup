import 'dart:math';

import 'package:equatable/equatable.dart';

/// An exam that BandUp can run a mock speaking test for. IELTS is the first one.
/// Screens and blocs depend on this interface, never on a concrete exam.
abstract interface class ExamModule {
  /// Stable id, e.g. `'ielts'`.
  String get id;

  /// Display name, e.g. "IELTS Speaking".
  String get name;

  /// One-line description of the real test ("How the test works" subtitle).
  String get summary;

  /// Approximate length of a full mock test, in minutes.
  int get fullTestMinutes;

  /// Ordered parts of the speaking test (Part 1, Part 2 cue card, ...).
  List<TestPart> get parts;

  /// What the test is scored on, e.g. "Fluency & Coherence".
  List<String> get criteria;

  /// Short explanation of the band scale, shown under the criteria.
  String get scoringNote;

  /// Target bands a student can pick on the Profile screen.
  List<double> get targetBands;

  /// Band ranges (overall + per criterion) computed in Dart from speech
  /// metrics, never by the LLM.
  BandReport score(SpeechMetrics metrics);

  /// The questions for one mock test, freshly picked so tests vary.
  MockTestScript createScript(Random random);

  /// Study notes for the Learn tab.
  List<LearnTopic> get guide;
}

/// One card on the Learn tab.
class LearnTopic extends Equatable {
  const LearnTopic({
    required this.title,
    required this.summary,
    this.points = const [],
  });

  final String title;
  final String summary;
  final List<String> points;

  @override
  List<Object?> get props => [title, summary, points];
}

/// What the examiner asks in one mock test.
class MockTestScript extends Equatable {
  const MockTestScript({
    required this.interviewQuestions,
    required this.cueCard,
    this.discussionQuestions = const [],
  });

  /// Part 1: short questions, asked one by one.
  final List<String> interviewQuestions;

  /// Part 2: the long-turn topic.
  final CueCard cueCard;

  /// Part 3: deeper questions linked to the cue card topic.
  final List<String> discussionQuestions;

  @override
  List<Object?> get props => [interviewQuestions, cueCard, discussionQuestions];
}

/// Part 2 topic card: "Describe …. You should say: … and explain …".
class CueCard extends Equatable {
  const CueCard({
    required this.topic,
    required this.prompts,
    required this.closing,
  });

  final String topic;
  final List<String> prompts;
  final String closing;

  /// The whole card as one text, e.g. for the feedback prompt.
  String get asText => '$topic You should say: ${prompts.join('; ')}; $closing';

  @override
  List<Object?> get props => [topic, prompts, closing];
}

/// One section of a speaking test.
class TestPart extends Equatable {
  const TestPart({
    required this.number,
    required this.title,
    required this.shortTitle,
    required this.description,
    required this.durationLabel,
  });

  /// 1-based position in the test.
  final int number;

  /// e.g. "Long turn (cue card)".
  final String title;

  /// e.g. "Cue card" (Home tiles).
  final String shortTitle;

  final String description;

  /// e.g. "3–4 min".
  final String durationLabel;

  @override
  List<Object?> get props => [
    number,
    title,
    shortTitle,
    description,
    durationLabel,
  ];
}

/// A score range such as 6.0–6.5. BandUp never shows a single score.
class BandRange extends Equatable {
  const BandRange(this.min, this.max) : assert(min <= max);

  final double min;
  final double max;

  double get mid => (min + max) / 2;

  @override
  List<Object?> get props => [min, max];

  @override
  String toString() => '${min.toStringAsFixed(1)}–${max.toStringAsFixed(1)}';
}

/// One scored criterion, e.g. "Fluency & Coherence 5.5–6.0".
class CriterionBand extends Equatable {
  const CriterionBand({
    required this.name,
    required this.shortName,
    required this.range,
    this.isEstimate = false,
  });

  /// e.g. "Fluency & Coherence".
  final String name;

  /// e.g. "Fluency" (tips, compare table).
  final String shortName;
  final BandRange range;

  /// True when the phone can only guess (on-device pronunciation scoring).
  final bool isEstimate;

  @override
  List<Object?> get props => [name, shortName, range, isEstimate];
}

/// Result of [ExamModule.score].
class BandReport extends Equatable {
  const BandReport({required this.overall, required this.criteria});

  final BandRange overall;
  final List<CriterionBand> criteria;

  @override
  List<Object?> get props => [overall, criteria];
}

/// Measurable features of spoken answers, extracted in Dart from the
/// transcript and the audio (see `SpeechAnalyzer`).
class SpeechMetrics extends Equatable {
  const SpeechMetrics({
    required this.speakingTime,
    required this.totalWords,
    required this.wordsPerMinute,
    required this.fillerCount,
    required this.longPauseCount,
    required this.wordVariety,
    required this.longWordRatio,
    required this.complexClauseRate,
    required this.meanClauseWords,
  });

  /// Length of the recorded answers.
  final Duration speakingTime;

  /// Words spoken, fillers (um, uh) not counted.
  final int totalWords;
  final double wordsPerMinute;

  /// "um", "uh", filler "like", "you know", ...
  final int fillerCount;

  /// Silences of 1.5 s or more in the middle of an answer.
  final int longPauseCount;

  /// Moving-average type/token ratio over 50-word windows (0..1). Unlike a
  /// plain unique-word ratio it does not drop just because the answer is long.
  final double wordVariety;

  /// Share of words with 7+ letters, a rough proxy for less common words.
  final double longWordRatio;

  /// Linking/subordinating words (because, although, which, ...) per 100
  /// words, a proxy for complex sentences.
  final double complexClauseRate;

  /// Average clause length in words: sentences, with comma splices split
  /// ("…, it is …"), so Whisper's comma-heavy punctuation doesn't inflate it.
  final double meanClauseWords;

  double get fillersPer100Words =>
      totalWords == 0 ? 0 : fillerCount * 100 / totalWords;

  double get longPausesPerMinute => speakingTime.inSeconds == 0
      ? 0
      : longPauseCount * 60 / speakingTime.inSeconds;

  @override
  List<Object?> get props => [
    speakingTime,
    totalWords,
    wordsPerMinute,
    fillerCount,
    longPauseCount,
    wordVariety,
    longWordRatio,
    complexClauseRate,
    meanClauseWords,
  ];
}
