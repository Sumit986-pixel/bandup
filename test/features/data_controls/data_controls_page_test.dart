import 'package:band_up/core/errors/result.dart';
import 'package:band_up/core/theme/app_theme.dart';
import 'package:band_up/features/data_controls/presentation/bloc/data_controls_bloc.dart';
import 'package:band_up/features/data_controls/presentation/view/data_controls_page.dart';
import 'package:band_up/features/mock_test/domain/recording_store.dart';
import 'package:band_up/features/model_download/domain/model_repository.dart';
import 'package:band_up/features/profile/domain/profile_repository.dart';
import 'package:band_up/features/results/domain/attempt_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockModels extends Mock implements ModelRepository {}

class _MockAttempts extends Mock implements AttemptRepository {}

class _MockRecordings extends Mock implements RecordingStore {}

class _MockProfiles extends Mock implements ProfileRepository {}

void main() {
  testWidgets('shows the three data cards and delete-everything', (
    tester,
  ) async {
    // The mockup size (390x844) with the real app theme.
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final models = _MockModels();
    final attempts = _MockAttempts();
    final recordings = _MockRecordings();
    when(() => models.bytesOnDisk()).thenAnswer((_) async => 700000000);
    when(() => recordings.bytes()).thenAnswer((_) async => 3000000);
    when(() => attempts.all()).thenAnswer((_) async => const Ok([]));

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: BlocProvider(
          create: (_) => DataControlsBloc(
            models: models,
            attempts: attempts,
            recordings: recordings,
            profiles: _MockProfiles(),
          )..add(const DataControlsStarted()),
          child: const DataControlsView(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('AI models'), findsOneWidget);
    expect(find.text('700 MB'), findsOneWidget);
    expect(find.text('Test history'), findsOneWidget);
    expect(find.text('No tests yet'), findsOneWidget);
    expect(find.text('Recordings'), findsOneWidget);
    expect(find.text('3 MB'), findsOneWidget);
    expect(find.text('Delete'), findsNWidgets(3));
    await tester.scrollUntilVisible(
      find.text('Delete everything and start over'),
      200,
    );
    expect(find.text('Delete everything and start over'), findsOneWidget);
  });
}
