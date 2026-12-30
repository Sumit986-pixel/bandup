import 'model_catalog.dart';

/// Hands downloaded, verified model files to the on-device runtime.
/// Implemented by `EdgeAiModelRuntime` (flutter_edge_ai); faked in tests.
abstract interface class ModelRuntime {
  /// Registers [spec]'s files (no copy). [paths] maps `ModelFile.fileName`
  /// to its absolute path on disk.
  Future<void> register(ModelSpec spec, Map<String, String> paths);

  /// Loads [spec] into memory once, so a model that cannot run on this phone
  /// fails here (on the download screen) and not in the middle of a test.
  Future<void> warmUp(ModelSpec spec);

  /// Closes every loaded model and forgets the registrations, so the files
  /// can be deleted ("Delete AI models"). The next test registers again.
  Future<void> unloadAll();
}
