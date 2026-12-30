import 'package:band_up/features/onboarding/presentation/bloc/onboarding_cubit.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('starts on the given page', () {
    expect(OnboardingCubit().state, 0);
    expect(OnboardingCubit(initialPage: 1).state, 1);
  });

  blocTest<OnboardingCubit, int>(
    'pageChanged emits the new page',
    build: OnboardingCubit.new,
    act: (c) => c.pageChanged(1),
    expect: () => [1],
    verify: (c) => expect(c.isLastPage, isTrue),
  );

  blocTest<OnboardingCubit, int>(
    'ignores pages out of range',
    build: OnboardingCubit.new,
    act: (c) => c
      ..pageChanged(-1)
      ..pageChanged(OnboardingCubit.pageCount),
    expect: () => <int>[],
  );
}
