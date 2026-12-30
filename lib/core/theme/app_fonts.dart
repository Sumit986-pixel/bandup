/// Font families bundled in assets/fonts (declared in pubspec.yaml).
/// Bundled, not downloaded, so text looks right offline and no request goes
/// to Google on first launch.
abstract final class AppFonts {
  /// Body text: Inter 400 / 500 / 600 / 700.
  static const body = 'Inter';

  /// Headings and big numbers: Space Grotesk 500 / 600 / 700.
  static const heading = 'SpaceGrotesk';
}
