import 'package:equatable/equatable.dart';

import '../../exams/exam_module.dart';
import '../errors/result.dart';

/// A plain phrase the student used and a stronger one to try.
class WordUpgrade extends Equatable {
  const WordUpgrade(this.from, this.to);

  final String from;
  final String to;

  @override
  List<Object?> get props => [from, to];
}

/// Written feedback on one spoken answer. Bands are NOT here: they are
/// computed in Dart by `ExamModule.score`, never by the LLM.
class SpeakingFeedback extends Equatable {
  const SpeakingFeedback({
    required this.summary,
    required this.strengths,
    required this.improvements,
    this.upgrades = const [],
  });

  final String summary;
  final List<String> strengths;
  final List<String> improvements;
  final List<WordUpgrade> upgrades;

  SpeakingFeedback copyWith({List<WordUpgrade>? upgrades}) => SpeakingFeedback(
    summary: summary,
    strengths: strengths,
    improvements: improvements,
    upgrades: upgrades ?? this.upgrades,
  );

  @override
  List<Object?> get props => [summary, strengths, improvements, upgrades];
}

/// Generates feedback. On-device today; a cloud implementation can be added
/// later without touching blocs.
abstract interface class AiService {
  /// [task] is what the student was asked (e.g. the Part 2 cue card), so the
  /// feedback can point out parts of the task they skipped.
  Future<Result<SpeakingFeedback>> evaluate(
    String transcript,
    ExamModule exam, {
    String? task,
  });
}
