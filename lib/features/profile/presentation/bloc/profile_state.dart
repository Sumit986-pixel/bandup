part of 'profile_bloc.dart';

enum ProfileStatus { loading, editing, saving, saved, error }

/// Single class: same form screen, only status / field values change.
final class ProfileState extends Equatable {
  const ProfileState({
    this.status = ProfileStatus.loading,
    this.name = '',
    this.targetBand = 7.0,
    this.testDate,
    this.firstLanguage = '',
    this.errorMessage,
  });

  final ProfileStatus status;
  final String name;
  final double targetBand;
  final DateTime? testDate;
  final String firstLanguage;
  final String? errorMessage;

  bool get isValid => name.trim().isNotEmpty && firstLanguage.isNotEmpty;

  ProfileState copyWith({
    ProfileStatus? status,
    String? name,
    double? targetBand,
    DateTime? Function()? testDate,
    String? firstLanguage,
    String? Function()? errorMessage,
  }) => ProfileState(
    status: status ?? this.status,
    name: name ?? this.name,
    targetBand: targetBand ?? this.targetBand,
    testDate: testDate != null ? testDate() : this.testDate,
    firstLanguage: firstLanguage ?? this.firstLanguage,
    errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
  );

  @override
  List<Object?> get props => [
    status,
    name,
    targetBand,
    testDate,
    firstLanguage,
    errorMessage,
  ];
}
