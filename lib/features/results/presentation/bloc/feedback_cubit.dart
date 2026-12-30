import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../mock_test/domain/audio_player_service.dart';

enum FeedbackTab { feedback, compare }

/// Screen 10 view state (single class: same screen, only the tab and the
/// play button change). The feedback data itself lives in ResultsBloc.
final class FeedbackViewState extends Equatable {
  const FeedbackViewState({
    this.tab = FeedbackTab.feedback,
    this.playing = false,
  });

  final FeedbackTab tab;

  /// The student's recorded answer is playing.
  final bool playing;

  FeedbackViewState copyWith({FeedbackTab? tab, bool? playing}) =>
      FeedbackViewState(tab: tab ?? this.tab, playing: playing ?? this.playing);

  @override
  List<Object?> get props => [tab, playing];
}

class FeedbackCubit extends Cubit<FeedbackViewState> {
  FeedbackCubit(this._player) : super(const FeedbackViewState());

  final AudioPlayerService _player;

  void selectTab(FeedbackTab tab) => emit(state.copyWith(tab: tab));

  /// Play / stop the recorded answer.
  Future<void> togglePlayback(String path) async {
    if (state.playing) {
      await _player.stop();
      return; // the playFile future below completes and resets the button
    }
    emit(state.copyWith(playing: true));
    try {
      await _player.playFile(path);
    } on Object {
      // Recording missing (temp files can be cleared): just reset.
    }
    if (!isClosed) emit(state.copyWith(playing: false));
  }

  @override
  Future<void> close() async {
    await _player.stop();
    await _player.dispose();
    return super.close();
  }
}
