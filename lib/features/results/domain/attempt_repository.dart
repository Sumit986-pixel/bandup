import '../../../core/errors/result.dart';
import 'attempt.dart';

abstract interface class AttemptRepository {
  /// All attempts, oldest first.
  Future<Result<List<Attempt>>> all();

  Future<Result<void>> add(Attempt attempt);

  /// Deletes every saved attempt.
  Future<Result<void>> clear();
}
