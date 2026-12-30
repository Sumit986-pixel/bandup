import 'package:band_up/core/ai/ai_service.dart';
import 'package:band_up/core/ai/feedback_prompt.dart';
import 'package:band_up/exams/ielts/ielts_module.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const exam = IeltsModule();

  group('build', () {
    test('names the exam and criteria, and never asks for a band', () {
      final prompt = FeedbackPrompt.build('I live in Pune.', exam);
      expect(prompt, contains('IELTS Speaking'));
      expect(prompt, contains('Lexical Resource'));
      expect(prompt, contains('Do not give a band score'));
      expect(prompt, contains('I live in Pune.'));
    });

    test('long transcripts are cut to fit the context window', () {
      final long = List.filled(3000, 'word').join(' ');
      final prompt = FeedbackPrompt.build(long, exam);
      expect(
        RegExp(r'\bword\b').allMatches(prompt).length,
        FeedbackPrompt.maxTranscriptWords,
      );
    });
  });

  group('parse', () {
    test('reads the requested layout', () {
      const reply = '''
SUMMARY: Clear answers with good range.
STRENGTHS:
- Natural linking words
- Good topic vocabulary
IMPROVEMENTS:
- Fewer fillers like "um"
- Extend answers with examples''';
      expect(
        FeedbackPrompt.parse(reply),
        const SpeakingFeedback(
          summary: 'Clear answers with good range.',
          strengths: ['Natural linking words', 'Good topic vocabulary'],
          improvements: [
            'Fewer fillers like "um"',
            'Extend answers with examples',
          ],
        ),
      );
    });

    test('tolerates markdown bold, numbers and inline first points', () {
      const reply = '''
**Summary:** Good effort.
**Strengths:** Confident tone
1. Varied grammar
**To improve:**
* Slow down''';
      final f = FeedbackPrompt.parse(reply);
      expect(f.summary, 'Good effort.');
      expect(f.strengths, ['Confident tone', 'Varied grammar']);
      expect(f.improvements, ['Slow down']);
    });

    test('reads better-word pairs, skipping unusable lines', () {
      const reply = '''
SUMMARY: Good.
BETTER WORDS:
- "very big" -> "a profound"
- “good” → “rewarding”
- nice -> nice
- no arrow here''';
      expect(FeedbackPrompt.parse(reply).upgrades, const [
        WordUpgrade('very big', 'a profound'),
        WordUpgrade('good', 'rewarding'),
      ]);
    });

    test('includes the task when given', () {
      final prompt = FeedbackPrompt.build(
        'It was fun.',
        exam,
        task: 'Describe a book you enjoyed.',
      );
      expect(prompt, contains('The student was asked: """Describe a book'));
      // Gemma 1B never filled "better words" in the eval: not asked anymore.
      expect(prompt, isNot(contains('BETTER WORDS:')));
    });

    test('warns that the text comes from speech recognition', () {
      final prompt = FeedbackPrompt.build('It was fun.', exam);
      expect(prompt, contains('speech recognition'));
      expect(prompt, contains('Do not comment on spelling'));
    });

    test('drops advice about transcription details', () {
      const reply = '''
IMPROVEMENTS:
- Use the plural "parents" instead of "parent".
- Check your spelling of "centre".
- Add a personal example to support your opinion.
STRENGTHS:
- Good use of punctuation.
- Clear opinion with a reason.''';
      final f = FeedbackPrompt.parse(reply);
      expect(f.improvements, [
        'Add a personal example to support your opinion.',
      ]);
      expect(f.strengths, ['Clear opinion with a reason.']);
    });

    test('drops template text the model copied instead of feedback', () {
      const reply = '''
SUMMARY: One sentence
IMPROVEMENTS:
- point
- Add a reason for each opinion.
STRENGTHS:
- point''';
      final f = FeedbackPrompt.parse(reply);
      expect(f.summary, isEmpty);
      expect(f.improvements, ['Add a reason for each opinion.']);
      expect(f.strengths, isEmpty);
    });

    test('unwraps [bracketed] points and a repeated label', () {
      const reply = '''
SUMMARY: SUMMARY: [Good fluency, but add detail.]
IMPROVEMENTS:
- [Describe his teaching methods.]''';
      final f = FeedbackPrompt.parse(reply);
      expect(f.summary, 'Good fluency, but add detail.');
      expect(f.improvements, ['Describe his teaching methods.']);
    });

    test('drops near-duplicate points and keeps at most 3', () {
      const reply = '''
IMPROVEMENTS:
- You could use stronger vocabulary like "I'd have preferred" or "I'd have found."
- You could use more precise words like "I'd have preferred" or "I'd have found."
- Explain why you chose the course.
- Add one example from your job.
- Slow down a little in the middle.''';
      expect(FeedbackPrompt.parse(reply).improvements, [
        'You could use stronger vocabulary like "I\'d have preferred" or '
            '"I\'d have found."',
        'Explain why you chose the course.',
        'Add one example from your job.',
      ]);
    });

    test('asks for advice to "you" and praise only in strengths', () {
      final prompt = FeedbackPrompt.build('It was fun.', exam);
      expect(prompt, contains('"you"'));
      expect(prompt, contains('starts with a verb'));
      expect(prompt, contains('praise only in STRENGTHS'));
    });

    test('drops assessments and praise written under IMPROVEMENTS', () {
      // Real Gemma reply from the 26 Dec phone test.
      const reply = '''
IMPROVEMENTS:
- Fluency – The student can express their ideas smoothly and can use appropriate vocabulary (e.g., "register services").
- Coherence – They provide an overall logical structure, which creates an understandable response.
- Your answer was clear and well organised.
- Explain why you wanted to learn the skill.
STRENGTHS:
- Good topic vocabulary.''';
      final f = FeedbackPrompt.parse(reply);
      expect(f.improvements, ['Explain why you wanted to learn the skill.']);
      expect(f.strengths, ['Good topic vocabulary.']);
    });

    test('keeps advice that also mentions something good', () {
      const reply = '''
IMPROVEMENTS:
- Use clear linking words like "however" between ideas.
- Your ideas are good, but add one personal example.''';
      expect(FeedbackPrompt.parse(reply).improvements, [
        'Use clear linking words like "however" between ideas.',
        'Your ideas are good, but add one personal example.',
      ]);
    });

    test('a "Criterion – advice" label becomes a colon title', () {
      const reply = '''
IMPROVEMENTS:
- Lexical Resource – Use a wider range of topic words.''';
      expect(FeedbackPrompt.parse(reply).improvements, [
        'Lexical Resource: Use a wider range of topic words.',
      ]);
    });

    test('free text without the layout becomes the summary', () {
      final f = FeedbackPrompt.parse('Nice answer overall, keep practising.');
      expect(f.summary, 'Nice answer overall, keep practising.');
      expect(f.strengths, isEmpty);
    });
  });
}
