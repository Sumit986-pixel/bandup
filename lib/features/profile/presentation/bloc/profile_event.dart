part of 'profile_bloc.dart';

sealed class ProfileEvent extends Equatable {
  const ProfileEvent();

  @override
  List<Object?> get props => [];
}

/// Load an existing profile (if any) into the form.
final class ProfileStarted extends ProfileEvent {
  const ProfileStarted();
}

final class ProfileNameChanged extends ProfileEvent {
  const ProfileNameChanged(this.name);
  final String name;

  @override
  List<Object?> get props => [name];
}

final class ProfileTargetBandSelected extends ProfileEvent {
  const ProfileTargetBandSelected(this.band);
  final double band;

  @override
  List<Object?> get props => [band];
}

/// `null` clears the optional test date.
final class ProfileTestDateChanged extends ProfileEvent {
  const ProfileTestDateChanged(this.date);
  final DateTime? date;

  @override
  List<Object?> get props => [date];
}

final class ProfileFirstLanguageChanged extends ProfileEvent {
  const ProfileFirstLanguageChanged(this.language);
  final String language;

  @override
  List<Object?> get props => [language];
}

final class ProfileSubmitted extends ProfileEvent {
  const ProfileSubmitted();
}
