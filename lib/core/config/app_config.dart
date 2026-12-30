/// Build-time configuration passed with `--dart-define`.
///
/// Never hardcode secrets here. Run or build with:
/// `fvm flutter run --dart-define=MODEL_URL=https://... --dart-define=PRIVACY_POLICY_URL=https://...`
abstract final class AppConfig {
  /// Base URL the models are downloaded from: the public GitHub release, e.g.
  /// `https://github.com/<user>/bandup-models/releases/download/models-v1`.
  /// Each file is fetched from `MODEL_URL/<file name>`, with no login or token.
  /// Required: without it the download screen shows a setup error.
  static const String modelBaseUrl = String.fromEnvironment('MODEL_URL');

  /// Public privacy policy page (e.g. the Vercel site in `privacy_site/`).
  /// `--dart-define=PRIVACY_POLICY_URL=https://...`. Empty hides the links;
  /// store builds must set it (Play and Apple require it in the app).
  static const String privacyPolicyUrl = String.fromEnvironment(
    'PRIVACY_POLICY_URL',
  );

  /// Terms of Use page. Defaults to `terms.html` next to the privacy policy
  /// (both are in `privacy_site/`); `--dart-define=TERMS_URL=...` overrides.
  static String get termsUrl => termsUrlFor(
    privacyPolicyUrl,
    override: const String.fromEnvironment('TERMS_URL'),
  );

  static String termsUrlFor(String privacyUrl, {String override = ''}) {
    if (override.isNotEmpty) return override;
    if (privacyUrl.isEmpty) return '';
    return Uri.parse(privacyUrl).resolve('terms.html').toString();
  }

  static bool get hasModelBaseUrl => modelBaseUrl.isNotEmpty;
  static bool get hasPrivacyPolicy => privacyPolicyUrl.isNotEmpty;
}
