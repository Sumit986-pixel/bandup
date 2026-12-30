import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../domain/profile.dart';
import '../domain/profile_repository.dart';

/// Stores the profile as JSON in shared_preferences (on this phone only).
final class ProfileRepositoryImpl implements ProfileRepository {
  ProfileRepositoryImpl(this._prefs);

  static const key = 'profile.v1';

  final SharedPreferencesAsync _prefs;

  @override
  Future<Result<Profile?>> get() async {
    try {
      final raw = await _prefs.getString(key);
      if (raw == null) return const Ok(null);
      return Ok(Profile.fromJson(jsonDecode(raw) as Map<String, Object?>));
    } on Exception catch (e) {
      return Err(StorageFailure('Could not read your profile: $e'));
    } on TypeError catch (e) {
      // Corrupt or old-format data.
      return Err(StorageFailure('Saved profile is unreadable: $e'));
    }
  }

  @override
  Future<Result<void>> save(Profile profile) async {
    try {
      await _prefs.setString(key, jsonEncode(profile.toJson()));
      return const Ok(null);
    } on Exception catch (e) {
      return Err(StorageFailure('Could not save your profile: $e'));
    }
  }

  @override
  Future<Result<void>> delete() async {
    try {
      await _prefs.remove(key);
      return const Ok(null);
    } on Exception catch (e) {
      return Err(StorageFailure('Could not delete your profile: $e'));
    }
  }
}
