import 'dart:async';
import 'dart:ui';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:go_router/go_router.dart';

import 'core/ai/on_device/edge_ai_model_runtime.dart';
import 'core/di/injection.dart';
import 'core/errors/result.dart';
import 'core/legal/model_licences.dart';
import 'core/router/app_router.dart';
import 'core/router/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'features/mock_test/domain/recording_store.dart';
import 'features/profile/domain/profile_repository.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Only send crash reports from release/profile builds; debug errors stay local.
  final crashlytics = FirebaseCrashlytics.instance;
  await crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode);

  // Errors thrown by the Flutter framework (build, layout, paint).
  FlutterError.onError = crashlytics.recordFlutterFatalError;
  // Uncaught async errors outside the framework.
  PlatformDispatcher.instance.onError = (error, stack) {
    crashlytics.recordError(error, stack, fatal: true);
    return true;
  };

  _registerFontLicenses();
  // AI model notices (Gemma's terms require its notice; Whisper is MIT).
  ModelLicences.register();
  // Register the on-device AI engines (Gemma, Whisper, Inflect) before any
  // model is installed or loaded. Downloads are ours (dio), not the package's.
  await EdgeAiModelRuntime.initializeEngines();
  await setupDi();
  // Recordings are only needed for the test just taken (its Results and
  // Feedback screens, which don't survive a restart): delete leftovers.
  unawaited(getIt<RecordingStore>().clear());

  // Returning students (profile saved) skip onboarding and open on Home.
  final hasProfile = switch (await getIt<ProfileRepository>().get()) {
    Ok(:final value) => value != null,
    Err() => false,
  };
  final router = createRouter(
    initialLocation: hasProfile ? AppRoutes.home : AppRoutes.welcome,
  );

  runApp(BandUpApp(router: router));
}

/// The bundled fonts are SIL OFL, which asks for the licence to ship with them.
void _registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    for (final (family, file) in [
      ('Inter', 'assets/fonts/OFL-Inter.txt'),
      ('Space Grotesk', 'assets/fonts/OFL-SpaceGrotesk.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([
        family,
      ], await rootBundle.loadString(file));
    }
  });
}

class BandUpApp extends StatelessWidget {
  const BandUpApp({super.key, required this.router});

  final GoRouter router;

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'BandUp',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: router,
    );
  }
}
