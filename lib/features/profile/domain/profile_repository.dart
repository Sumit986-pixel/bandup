import '../../../core/errors/result.dart';
import 'profile.dart';

abstract interface class ProfileRepository {
  /// The saved profile, or `Ok(null)` if the student has not set one up yet.
  Future<Result<Profile?>> get();

  Future<Result<void>> save(Profile profile);

  /// Removes the profile ("Delete everything").
  Future<Result<void>> delete();
}
