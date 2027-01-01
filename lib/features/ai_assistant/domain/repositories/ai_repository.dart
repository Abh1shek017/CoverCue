import '../../../documents/domain/models/document_models.dart';
import '../models/chat_models.dart';

/// Abstract AI gateway allowing Firebase AI Logic (Gemini Flash) in production
/// and clean fakes/mocks in tests without leaking vendor SDK details into UI.
abstract interface class AiRepository {
  Future<AiAnswerResult> answerQuestion({
    required String documentId,
    required String documentTitle,
    required String question,
    required List<TextChunk> retrievedChunks,
  });
}
