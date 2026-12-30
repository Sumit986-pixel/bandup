import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../../core/errors/failure.dart';
import '../../../core/errors/result.dart';
import '../domain/recording_store.dart';

/// Answers live in `<temp>/answers`. They are only needed for the Results
/// and Feedback screens of the test just taken, so old ones are deleted at
/// start-up (and the OS may clear the temp folder at any time).
final class TempRecordingStore implements RecordingStore {
  const TempRecordingStore({this.root});

  /// For tests; defaults to the app's temp folder.
  final Future<Directory> Function()? root;

  @override
  Future<String> directory() async {
    final base = await (root ?? getTemporaryDirectory)();
    return '${base.path}/answers';
  }

  @override
  Future<int> bytes() async {
    final dir = Directory(await directory());
    if (!await dir.exists()) return 0;
    var total = 0;
    await for (final e in dir.list(followLinks: false)) {
      if (e is File) total += await e.length();
    }
    return total;
  }

  @override
  Future<Result<void>> clear({Duration? olderThan}) async {
    try {
      final dir = Directory(await directory());
      if (!await dir.exists()) return const Ok(null);
      final cutoff = olderThan == null
          ? null
          : DateTime.now().subtract(olderThan);
      await for (final e in dir.list(followLinks: false)) {
        if (e is! File) continue;
        if (cutoff == null || (await e.lastModified()).isBefore(cutoff)) {
          await e.delete();
        }
      }
      return const Ok(null);
    } on FileSystemException catch (e) {
      return Err(StorageFailure('Could not delete recordings: ${e.message}'));
    }
  }
}
