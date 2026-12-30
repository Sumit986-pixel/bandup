import 'package:hive_ce/hive_ce.dart';

import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../domain/attempt.dart';
import '../domain/attempt_repository.dart';

/// Stores attempts as plain maps in a Hive box (no type adapters needed).
final class AttemptRepositoryImpl implements AttemptRepository {
  AttemptRepositoryImpl(this._box);

  static const boxName = 'attempts';

  final Box<Map<dynamic, dynamic>> _box;

  @override
  Future<Result<List<Attempt>>> all() async {
    try {
      final attempts = _box.values.map(Attempt.fromJson).toList()
        ..sort((a, b) => a.completedAt.compareTo(b.completedAt));
      return Ok(attempts);
    } on Exception catch (e) {
      return Err(StorageFailure('Could not read past tests: $e'));
    } on TypeError catch (e) {
      return Err(StorageFailure('Saved tests are unreadable: $e'));
    }
  }

  @override
  Future<Result<void>> add(Attempt attempt) async {
    try {
      await _box.add(attempt.toJson());
      return const Ok(null);
    } on Exception catch (e) {
      return Err(StorageFailure('Could not save this test: $e'));
    }
  }

  @override
  Future<Result<void>> clear() async {
    try {
      await _box.clear();
      return const Ok(null);
    } on Exception catch (e) {
      return Err(StorageFailure('Could not delete your history: $e'));
    }
  }
}
