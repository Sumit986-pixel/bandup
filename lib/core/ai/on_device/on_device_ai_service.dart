import 'package:flutter_edge_ai/flutter_edge_ai.dart';

import '../../../exams/exam_module.dart';
import '../../errors/failure.dart';
import '../../errors/result.dart';
import '../ai_service.dart';
import '../feedback_prompt.dart';
import 'edge_ai_model_runtime.dart';

/// Feedback from Gemma 3 1B, fully on the phone.
final class OnDeviceAiService implements AiService {
  OnDeviceAiService(this._runtime);

  final EdgeAiModelRuntime _runtime;

  @override
  Future<Result<SpeakingFeedback>> evaluate(
    String transcript,
    ExamModule exam, {
    String? task,
  }) async {
    if (transcript.trim().isEmpty) {
      return const Err(AiFailure("We couldn't hear an answer to review."));
    }
    InferenceChat? chat;
    try {
      final model = await _runtime.llm();
      // A fresh chat per answer (closed below): no history from earlier
      // answers leaks in. Low temperature keeps feedback focused.
      chat = await model.openChat(
        modelType: ModelType.gemmaIt,
        temperature: 0.3,
        topK: 40,
        topP: 0.9,
        maxOutputTokens: 500, // feedback is short; caps time on slow phones
      );
      await chat.addQueryChunk(
        Message.text(
          text: FeedbackPrompt.build(transcript, exam, task: task),
          isUser: true,
        ),
      );
      final response = await chat.generateChatResponse();
      if (response is! TextResponse || response.token.trim().isEmpty) {
        return const Err(AiFailure('The AI examiner gave no feedback.'));
      }
      return Ok(FeedbackPrompt.parse(response.token));
    } on Object catch (e) {
      return Err(AiFailure('Could not generate feedback: $e'));
    } finally {
      await chat?.close();
    }
  }
}
