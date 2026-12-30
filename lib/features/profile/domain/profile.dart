import 'package:equatable/equatable.dart';

/// Local-only student profile (no account in the MVP).
class Profile extends Equatable {
  const Profile({
    required this.name,
    required this.targetBand,
    required this.firstLanguage,
    this.testDate,
  });

  final String name;

  /// e.g. 7.0. The highest option is shown as "8.0+".
  final double targetBand;

  final String firstLanguage;

  /// Optional real test date, used for "67 days to your test".
  final DateTime? testDate;

  Map<String, Object?> toJson() => {
    'name': name,
    'targetBand': targetBand,
    'firstLanguage': firstLanguage,
    'testDate': testDate?.toIso8601String(),
  };

  factory Profile.fromJson(Map<String, Object?> json) => Profile(
    name: json['name']! as String,
    targetBand: (json['targetBand']! as num).toDouble(),
    firstLanguage: json['firstLanguage']! as String,
    testDate: switch (json['testDate']) {
      final String iso => DateTime.parse(iso),
      _ => null,
    },
  );

  @override
  List<Object?> get props => [name, targetBand, firstLanguage, testDate];
}
