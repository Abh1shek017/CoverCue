import 'dart:async';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/services/firebase_bootstrap.dart';
import '../../documents/domain/models/document_models.dart';
import '../domain/models/chat_models.dart';
import '../domain/repositories/ai_repository.dart';
import 'citation_verifier.dart';

/// Production AI repository powered by Firebase AI Logic (Gemini Flash)
/// with App Check protection and zero hardcoded API keys.
class FirebaseAiRepository implements AiRepository {
  FirebaseAiRepository({
    required this._firebaseBootstrap,
    this._verifier = const CitationVerifier(),
    this.modelName = 'gemini-3.5-flash-lite',
  });

  final FirebaseBootstrap _firebaseBootstrap;
  final CitationVerifier _verifier;
  final String modelName;

  @override
  Future<AiAnswerResult> answerQuestion({
    required String documentId,
    required String documentTitle,
    required String question,
    required List<TextChunk> retrievedChunks,
  }) async {
    if (!_firebaseBootstrap.isConfigured) {
      throw const FirebaseNotConfiguredException(
        'Firebase AI is not linked yet. Connect your Firebase project with flutterfire configure to ask live Gemini questions.',
      );
    }
    if (retrievedChunks.isEmpty) {
      return const AiAnswerResult(
        answer:
            'No readable text was extracted from this document yet. Please rescan or retry OCR first.',
        foundEvidence: false,
        verifiedCitations: [],
        evidenceNote: 'Document has zero indexed passages.',
      );
    }

    final schema = Schema.object(
      properties: {
        'answer': Schema.string(
          description:
              'Clear, plain-language explanation suitable for sharing directly with an insurance client.',
        ),
        'foundEvidence': Schema.boolean(
          description:
              'True only when the provided passages directly support the answer.',
        ),
        'evidenceNote': Schema.string(
          description:
              'Short note distinguishing direct document facts from missing/unavailable information.',
        ),
        'followUpQuestions': Schema.array(
          description:
              '2 to 3 short, practical follow-up questions a user could ask next about these passages.',
          items: Schema.string(
            description: 'Short follow-up question under 60 characters.',
          ),
        ),
        'citations': Schema.array(
          items: Schema.object(
            properties: {
              'chunkId': Schema.string(
                description: 'Exact chunkId copied from the provided passages.',
              ),
              'pageNumber': Schema.integer(
                description: 'Exact 1-indexed page number matching chunkId.',
              ),
              'sectionTitle': Schema.string(
                description: 'Section heading if present, otherwise empty.',
              ),
              'quotedText': Schema.string(
                description: 'Short verbatim quote copied from that passage.',
              ),
            },
          ),
        ),
      },
    );

    final model = FirebaseAI.googleAI().generativeModel(
      model: modelName,
      generationConfig: GenerationConfig(
        responseMimeType: 'application/json',
        responseSchema: schema,
        temperature: 0.1,
      ),
      systemInstruction: Content.system(
        'You are CoverCue, a grounded insurance document assistant. '
        'Answer strictly using ONLY the provided passages. '
        'Never invent policy numbers, limits, dates, exclusions, or citations. '
        'Every citation must use an exact chunkId and pageNumber from the passages. '
        'If the passages do not contain enough evidence, set foundEvidence to false, '
        'return an empty citations array, and state clearly what is missing. '
        'Also include 2 to 3 short practical followUpQuestions grounded in the document.',
      ),
    );

    final passagesText = retrievedChunks.map((c) {
      final section = (c.sectionTitle == null || c.sectionTitle!.isEmpty)
          ? 'General'
          : c.sectionTitle!;
      return '[chunkId=${c.id} | page=${c.pageNumber} | section=$section]\n${c.content}';
    }).join('\n\n---\n\n');

    final prompt = '''
Document: $documentTitle

Passages:
$passagesText

Question: $question
''';

    try {
      final response = await model
          .generateContent([Content.text(prompt)])
          .timeout(AppConstants.aiRequestTimeout);
      final raw = response.text;
      if (raw == null || raw.trim().isEmpty) {
        throw const AiException('Gemini returned an empty response.');
      }

      return _verifier.verifyJsonResponse(
        rawJson: raw,
        documentId: documentId,
        documentTitle: documentTitle,
        retrievedChunks: retrievedChunks,
      );
    } on TimeoutException catch (e) {
      throw NetworkException(
        'AI request timed out. Please check your connection and retry.',
        cause: e,
      );
    } on AppException {
      rethrow;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('CoverCue AI error: $e');
      }
      throw AiException(
        e.toString().replaceFirst(RegExp(r'^Exception:\s*'), ''),
        cause: e,
      );
    }
  }
}
