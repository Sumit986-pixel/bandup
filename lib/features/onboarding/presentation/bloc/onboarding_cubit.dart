import 'package:flutter_bloc/flutter_bloc.dart';

/// Tracks which onboarding page is visible (0 = Welcome, 1 = IELTS basics).
class OnboardingCubit extends Cubit<int> {
  OnboardingCubit({int initialPage = 0}) : super(initialPage);

  static const pageCount = 2;

  bool get isLastPage => state == pageCount - 1;

  void pageChanged(int page) {
    if (page >= 0 && page < pageCount) emit(page);
  }
}
