import 'dart:math';

import '../exam_module.dart';
import 'ielts_question_bank.dart';
import 'ielts_scoring.dart';

/// IELTS Speaking, the first exam module. Copy matches docs/mockups.
final class IeltsModule implements ExamModule {
  const IeltsModule();

  @override
  String get id => 'ielts';

  @override
  String get name => 'IELTS Speaking';

  @override
  String get summary =>
      'A face-to-face interview with an examiner, 11–14 minutes, in three parts.';

  @override
  int get fullTestMinutes => 14;

  @override
  List<TestPart> get parts => const [
    TestPart(
      number: 1,
      title: 'Introduction',
      shortTitle: 'Interview',
      description: 'Short questions about you: home, work, studies, hobbies.',
      durationLabel: '4–5 min',
    ),
    TestPart(
      number: 2,
      title: 'Long turn (cue card)',
      shortTitle: 'Cue card',
      description:
          '1 minute to prepare, then speak for up to 2 minutes on a topic.',
      durationLabel: '3–4 min',
    ),
    TestPart(
      number: 3,
      title: 'Discussion',
      shortTitle: 'Discussion',
      description:
          'Deeper, more abstract questions linked to the Part 2 topic.',
      durationLabel: '4–5 min',
    ),
  ];

  @override
  List<String> get criteria => const [
    IeltsScoring.fluency,
    IeltsScoring.lexical,
    IeltsScoring.grammar,
    IeltsScoring.pronunciation,
  ];

  @override
  String get scoringNote =>
      'Bands go from 0 to 9 in half steps. BandUp shows a range, like 6.0–6.5, '
      'so you see an honest estimate.';

  @override
  List<double> get targetBands => const [6.0, 6.5, 7.0, 7.5, 8.0];

  @override
  MockTestScript createScript(Random random) => IeltsQuestionBank.pick(random);

  @override
  BandReport score(SpeechMetrics metrics) => IeltsScoring.score(metrics);

  @override
  List<LearnTopic> get guide => const [
    LearnTopic(
      title: 'Fluency & Coherence',
      summary: 'Speak at length without long stops, and link your ideas.',
      points: [
        'Aim for a steady pace of about 120 words a minute.',
        'Replace “um” with a short silent pause.',
        'Use linkers: “firstly”, “on top of that”, “as a result”.',
        'Buy time naturally: “That is an interesting question…”.',
      ],
    ),
    LearnTopic(
      title: 'Lexical Resource',
      summary: 'Use a range of words, including less common ones, accurately.',
      points: [
        'Avoid repeating the same word: “good” → “rewarding”, “useful”.',
        'Learn topic phrases (travel, work, technology) as chunks.',
        'Paraphrase the question instead of repeating it.',
        'A natural idiom helps; a forced one does not.',
      ],
    ),
    LearnTopic(
      title: 'Grammar Range & Accuracy',
      summary: 'Mix simple and complex sentences with few errors.',
      points: [
        'Use “because”, “although”, “which”, “if” to build longer sentences.',
        'Show different tenses: past stories, future plans, present habits.',
        'Conditionals are useful in Part 3: “If I could…, I would…”.',
      ],
    ),
    LearnTopic(
      title: 'Pronunciation',
      summary: 'Be easy to understand: clear sounds, stress and intonation.',
      points: [
        'Stress the important word in each sentence.',
        'Slow down slightly on numbers and names.',
        'An accent is fine; clarity is what is scored.',
      ],
    ),
    LearnTopic(
      title: 'Part 1 · Interview',
      summary:
          'Answer in 2–3 sentences: a direct answer, a reason, an example.',
      points: [
        '“Yes, I do. Mainly because… For example, last week…”',
        'Do not memorise answers; examiners notice.',
      ],
    ),
    LearnTopic(
      title: 'Part 2 · Cue card',
      summary:
          'Use the minute to note keywords, then talk for the full 2 minutes.',
      points: [
        'Cover every prompt on the card, in order.',
        'Tell a short story with details: when, where, who, how you felt.',
        'Finish with the “explain why” point; it is the richest part.',
      ],
    ),
    LearnTopic(
      title: 'Part 3 · Discussion',
      summary: 'Give opinions about society, with reasons and examples.',
      points: [
        'State your view, explain why, then consider the other side.',
        'Talk about people in general, not only yourself.',
        'Compare past and present, or your country and others.',
      ],
    ),
    LearnTopic(
      title: 'How BandUp scores you',
      summary:
          'Bands are estimated on your phone from what can be measured: pace, '
          'pauses, fillers, word variety and sentence complexity.',
      points: [
        'You always get a range, because a phone cannot mark like an examiner.',
        'Speech-to-text misses about 1 word in 10, so grammar is scored leniently.',
        'Pronunciation is a rough estimate (shown in amber).',
        'The AI examiner writes tips only; it never sets your band.',
      ],
    ),
  ];
}
