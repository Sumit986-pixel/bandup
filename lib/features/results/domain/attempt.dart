import 'package:equatable/equatable.dart';

import '../../../exams/exam_module.dart';
import '../../mock_test/domain/mock_test_session.dart';

/// Part 2 numbers kept for the "Compare attempts" table.
class AnswerStats extends Equatable {
  const AnswerStats({
    required this.fluency,
    required this.wordsPerMinute,
    required this.fillers,
    required this.longPauses,
    required this.talkTime,
  });

  /// Fluency band range for this answer alone.
  final BandRange fluency;
  final int wordsPerMinute;
  final int fillers;
  final int longPauses;
  final Duration talkTime;

  Map<String, Object?> toJson() => {
    'fluencyMin': fluency.min,
    'fluencyMax': fluency.max,
    'wpm': wordsPerMinute,
    'fillers': fillers,
    'longPauses': longPauses,
    'talkMs': talkTime.inMilliseconds,
  };

  factory AnswerStats.fromJson(Map<Object?, Object?> json) => AnswerStats(
    fluency: BandRange(
      (json['fluencyMin']! as num).toDouble(),
      (json['fluencyMax']! as num).toDouble(),
    ),
    wordsPerMinute: (json['wpm']! as num).toInt(),
    fillers: (json['fillers']! as num).toInt(),
    longPauses: (json['longPauses']! as num).toInt(),
    talkTime: Duration(milliseconds: (json['talkMs']! as num).toInt()),
  );

  @override
  List<Object?> get props => [
    fluency,
    wordsPerMinute,
    fillers,
    longPauses,
    talkTime,
  ];
}

/// One finished mock test or one-part practice, saved on the phone.
class Attempt extends Equatable {
  const Attempt({
    required this.examId,
    required this.completedAt,
    required this.band,
    this.criteria = const [],
    this.scope = TestScope.full,
    this.cueCardTopic = '',
    this.part2,
  });

  final String examId;
  final DateTime completedAt;

  /// Overall estimate for what was recorded.
  final BandRange band;
  final List<CriterionBand> criteria;

  /// Full mock or one-part practice; only full mocks feed Home's chart.
  final TestScope scope;

  bool get isFullMock => scope == TestScope.full;

  /// Part 2 topic, to match a re-record with its original.
  final String cueCardTopic;

  /// Null if Part 2 had no usable answer.
  final AnswerStats? part2;

  Map<String, Object?> toJson() => {
    'examId': examId,
    'completedAt': completedAt.toIso8601String(),
    'bandMin': band.min,
    'bandMax': band.max,
    'criteria': [
      for (final c in criteria)
        {
          'name': c.name,
          'short': c.shortName,
          'min': c.range.min,
          'max': c.range.max,
          'estimate': c.isEstimate,
        },
    ],
    'scope': scope.name,
    'cueCardTopic': cueCardTopic,
    if (part2 case final p?) 'part2': p.toJson(),
  };

  /// Missing fields (attempts saved by older versions) get defaults.
  factory Attempt.fromJson(Map<Object?, Object?> json) => Attempt(
    examId: json['examId']! as String,
    completedAt: DateTime.parse(json['completedAt']! as String),
    band: BandRange(
      (json['bandMin']! as num).toDouble(),
      (json['bandMax']! as num).toDouble(),
    ),
    criteria: [
      for (final c in (json['criteria'] as List<Object?>?) ?? const [])
        if (c case final Map<Object?, Object?> m)
          CriterionBand(
            name: m['name']! as String,
            shortName: m['short']! as String,
            range: BandRange(
              (m['min']! as num).toDouble(),
              (m['max']! as num).toDouble(),
            ),
            isEstimate: m['estimate'] as bool? ?? false,
          ),
    ],
    scope: switch (json['scope']) {
      final String name => TestScope.values.asNameMap()[name] ?? TestScope.full,
      // Saved before scopes existed: only Part 2 re-records were partial.
      _ when json['partTwoOnly'] == true => TestScope.longTurn,
      _ => TestScope.full,
    },
    cueCardTopic: json['cueCardTopic'] as String? ?? '',
    part2: switch (json['part2']) {
      final Map<Object?, Object?> p => AnswerStats.fromJson(p),
      _ => null,
    },
  );

  @override
  List<Object?> get props => [
    examId,
    completedAt,
    band,
    criteria,
    scope,
    cueCardTopic,
    part2,
  ];
}
