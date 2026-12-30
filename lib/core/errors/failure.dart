import 'package:equatable/equatable.dart';

/// Domain-level error. Repositories map package/platform exceptions to these.
sealed class Failure extends Equatable {
  const Failure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

final class DeviceFailure extends Failure {
  const DeviceFailure(super.message);
}

final class NetworkFailure extends Failure {
  const NetworkFailure(super.message);
}

final class StorageFailure extends Failure {
  const StorageFailure(super.message);
}

final class AiFailure extends Failure {
  const AiFailure(super.message);
}

final class UnexpectedFailure extends Failure {
  const UnexpectedFailure(super.message);
}
