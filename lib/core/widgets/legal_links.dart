import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config/app_config.dart';
import '../legal/model_licences.dart';
import '../theme/app_colors.dart';
import '../theme/app_fonts.dart';

enum LegalLink { terms, privacy, licences }

/// "Terms of use · Privacy policy · Open-source licences" as tappable text.
///
/// Terms and Privacy open the web pages (`privacy_site/`, URLs from
/// `--dart-define`). Without a URL: debug builds still show the link and
/// tapping it explains what is missing; release builds hide it (a dead link
/// would fail store review). Licences opens Flutter's licences page, which
/// includes the AI model notices ([ModelLicences]).
class LegalLinks extends StatefulWidget {
  const LegalLinks({
    super.key,
    required this.links,
    this.prefix = '',
    this.separator = ' · ',
    this.lastSeparator,
    this.textAlign = TextAlign.start,
    this.privacyUrl = AppConfig.privacyPolicyUrl,
    this.termsUrl,
    this.showWhenMissing = !kReleaseMode,
  });

  final List<LegalLink> links;

  /// Text before the links, e.g. "By continuing, you agree to our ".
  final String prefix;
  final String separator;

  /// Separator before the last link, e.g. " and ".
  final String? lastSeparator;
  final TextAlign textAlign;

  /// For tests; default to the build-time URLs.
  final String privacyUrl;
  final String? termsUrl;

  /// Show web links even without a URL (debug builds).
  final bool showWhenMissing;

  @override
  State<LegalLinks> createState() => _LegalLinksState();
}

class _LegalLinksState extends State<LegalLinks> {
  final _recognizers = <TapGestureRecognizer>[];

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  String get _termsUrl =>
      widget.termsUrl ?? AppConfig.termsUrlFor(widget.privacyUrl);

  String _url(LegalLink link) => switch (link) {
    LegalLink.terms => _termsUrl,
    LegalLink.privacy => widget.privacyUrl,
    LegalLink.licences => '',
  };

  static String _label(LegalLink link) => switch (link) {
    LegalLink.terms => 'Terms of use',
    LegalLink.privacy => 'Privacy policy',
    LegalLink.licences => 'Open-source licences',
  };

  @override
  Widget build(BuildContext context) {
    final visible = [
      for (final link in widget.links)
        if (link == LegalLink.licences ||
            _url(link).isNotEmpty ||
            widget.showWhenMissing)
          link,
    ];
    if (visible.isEmpty) return const SizedBox.shrink();

    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();

    const style = TextStyle(
      fontFamily: AppFonts.body,
      fontSize: 12,
      height: 1.45,
      color: AppColors.textSecondary,
    );
    const linkStyle = TextStyle(
      color: AppColors.primary,
      fontWeight: FontWeight.w600,
      decoration: TextDecoration.underline,
      decorationColor: AppColors.primary,
    );

    final spans = <InlineSpan>[TextSpan(text: widget.prefix)];
    for (final (i, link) in visible.indexed) {
      if (i > 0) {
        final last = i == visible.length - 1;
        spans.add(
          TextSpan(
            text: last
                ? (widget.lastSeparator ?? widget.separator)
                : widget.separator,
          ),
        );
      }
      final recognizer = TapGestureRecognizer()
        ..onTap = () => _open(context, link);
      _recognizers.add(recognizer);
      spans.add(
        TextSpan(text: _label(link), style: linkStyle, recognizer: recognizer),
      );
    }

    return Text.rich(
      TextSpan(style: style, children: spans),
      textAlign: widget.textAlign,
    );
  }

  Future<void> _open(BuildContext context, LegalLink link) async {
    if (link == LegalLink.licences) {
      showLicensePage(
        context: context,
        applicationName: 'BandUp',
        applicationLegalese: ModelLicences.gemmaNotice,
      );
      return;
    }
    final url = _url(link);
    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No web address in this build yet. Run with '
            '--dart-define=PRIVACY_POLICY_URL=https://your-site/',
          ),
        ),
      );
      return;
    }
    final ok = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not open $url')));
    }
  }
}
