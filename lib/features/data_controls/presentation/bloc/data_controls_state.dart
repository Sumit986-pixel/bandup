part of 'data_controls_bloc.dart';

enum DataStatus { loading, ready }

enum DataItem { models, history, recordings, everything }

/// Single class: one screen; sizes, the running delete and a message change.
final class DataControlsState extends Equatable {
  const DataControlsState({
    this.status = DataStatus.loading,
    this.modelBytes = 0,
    this.recordingBytes = 0,
    this.attemptCount = 0,
    this.working,
    this.message,
    this.deletedEverything = false,
  });

  final DataStatus status;
  final int modelBytes;
  final int recordingBytes;
  final int attemptCount;

  /// The delete in progress, if any.
  final DataItem? working;

  /// Result of the last delete, shown once.
  final String? message;

  /// The profile is gone too: the app returns to Welcome.
  final bool deletedEverything;

  DataControlsState copyWith({
    DataStatus? status,
    int? modelBytes,
    int? recordingBytes,
    int? attemptCount,
    DataItem? Function()? working,
    String? Function()? message,
    bool? deletedEverything,
  }) => DataControlsState(
    status: status ?? this.status,
    modelBytes: modelBytes ?? this.modelBytes,
    recordingBytes: recordingBytes ?? this.recordingBytes,
    attemptCount: attemptCount ?? this.attemptCount,
    working: working != null ? working() : this.working,
    message: message != null ? message() : this.message,
    deletedEverything: deletedEverything ?? this.deletedEverything,
  );

  @override
  List<Object?> get props => [
    status,
    modelBytes,
    recordingBytes,
    attemptCount,
    working,
    message,
    deletedEverything,
  ];
}
