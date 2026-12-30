import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ai/model_catalog.dart';
import '../../../core/di/injection.dart';
import '../../../core/router/app_routes.dart';
import '../../model_download/domain/model_repository.dart';
import '../domain/mock_test_session.dart';

/// Starts a full mock or a one-part practice from Home / Practice.
///
/// First time: Device check → download. Once the models are on the phone,
/// go to the download screen, which only loads them and offers "Start".
/// The [request] rides along as the route extra to the test itself.
Future<void> startTest(BuildContext context, TestRequest request) async {
  final models = getIt<ModelRepository>();
  var ready = true;
  for (final spec in ModelCatalog.all) {
    if (!await models.isDownloaded(spec)) ready = false;
  }
  if (!context.mounted) return;
  await context.push(
    ready ? AppRoutes.modelDownload : AppRoutes.deviceCheck,
    extra: request,
  );
}

/// The request passed to the current route, or a full mock.
TestRequest requestOf(BuildContext context) =>
    switch (GoRouterState.of(context).extra) {
      final TestRequest r => r,
      _ => TestRequest.fullMock,
    };
