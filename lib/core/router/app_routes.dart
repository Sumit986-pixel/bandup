import '../../features/mock_test/domain/mock_test_session.dart';

/// Route paths for the 10 MVP screens plus Part 3 and the tabs.
abstract final class AppRoutes {
  static const welcome = '/';
  static const ieltsBasics = '/ielts-basics';
  static const profile = '/profile';
  static const home = '/home';
  static const deviceCheck = '/device-check';
  static const modelDownload = '/model-download';
  static const part1 = '/test/part-1';
  static const part2 = '/test/part-2';
  static const part3 = '/test/part-3';

  // Bottom-bar tabs (Home is the first).
  static const practice = '/practice';
  static const progress = '/progress';
  static const learn = '/learn';

  /// "Your data": storage and delete controls.
  static const data = '/data';

  /// First screen of a test. The `TestRequest` travels as the route extra
  /// (Device check → Download → test) and picks the parts to run.
  static String entryFor(TestScope scope) => switch (scope) {
    TestScope.full || TestScope.interview => part1,
    TestScope.longTurn => part2,
    TestScope.discussion => part3,
  };

  /// extra: the finished `MockTestSession`.
  /// Feedback's extra: the Results screen's `ResultsBloc`.
  static const results = '/results';
  static const feedback = '/feedback';
}
