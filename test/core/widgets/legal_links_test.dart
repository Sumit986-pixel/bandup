import 'package:band_up/core/config/app_config.dart';
import 'package:band_up/core/legal/model_licences.dart';
import 'package:band_up/core/widgets/legal_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget app(Widget child) => MaterialApp(home: Scaffold(body: child));

  testWidgets('onboarding sentence with terms and privacy', (tester) async {
    await tester.pumpWidget(
      app(
        const LegalLinks(
          links: [LegalLink.terms, LegalLink.privacy],
          prefix: 'By continuing, you agree to our ',
          lastSeparator: ' and ',
          privacyUrl: 'https://example.com/',
        ),
      ),
    );
    expect(
      find.text(
        'By continuing, you agree to our Terms of use and Privacy policy',
        findRichText: true,
      ),
      findsOneWidget,
    );
  });

  testWidgets('release build without URLs: web links hidden, licences kept', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        const LegalLinks(
          links: [LegalLink.privacy, LegalLink.terms, LegalLink.licences],
          privacyUrl: '',
          showWhenMissing: false,
        ),
      ),
    );
    expect(
      find.text('Open-source licences', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('Privacy policy'), findsNothing);
  });

  testWidgets('nothing to show: empty', (tester) async {
    await tester.pumpWidget(
      app(
        const LegalLinks(
          links: [LegalLink.terms, LegalLink.privacy],
          privacyUrl: '',
          showWhenMissing: false,
        ),
      ),
    );
    expect(find.byType(RichText), findsNothing);
  });

  testWidgets('debug build without a URL: tap explains', (tester) async {
    await tester.pumpWidget(
      app(
        const LegalLinks(
          links: [LegalLink.privacy],
          privacyUrl: '',
          showWhenMissing: true,
        ),
      ),
    );
    await tester.tap(find.text('Privacy policy', findRichText: true));
    await tester.pump();
    expect(find.textContaining('PRIVACY_POLICY_URL'), findsOneWidget);
  });

  group('terms URL', () {
    test('defaults to terms.html next to the privacy policy', () {
      expect(
        AppConfig.termsUrlFor('https://bandup.vercel.app/'),
        'https://bandup.vercel.app/terms.html',
      );
      expect(
        AppConfig.termsUrlFor('https://bandup.vercel.app'),
        'https://bandup.vercel.app/terms.html',
      );
      expect(
        AppConfig.termsUrlFor('https://bandup.vercel.app/index.html'),
        'https://bandup.vercel.app/terms.html',
      );
    });

    test('override wins; no privacy URL means no terms URL', () {
      expect(
        AppConfig.termsUrlFor('https://a.app/', override: 'https://b.app/t'),
        'https://b.app/t',
      );
      expect(AppConfig.termsUrlFor(''), '');
    });
  });

  test('model notices include the Gemma notice and Whisper MIT', () {
    final all = ModelLicences.entries.map((e) => e.$2).join('\n');
    expect(all, contains(ModelLicences.gemmaNotice));
    expect(all, contains('prohibited_use_policy'));
    expect(all, contains('MIT License'));
    expect(all, contains('Copyright (c) 2022 OpenAI'));
  });
}
