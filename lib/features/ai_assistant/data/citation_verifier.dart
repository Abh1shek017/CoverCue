import 'dart:convert';

import '../../../core/errors/app_exception.dart';
import '../../documents/domain/models/document_models.dart';
import '../domain/models/chat_models.dart';

/// Strictly parses and verifies structured AI JSON answers against the exact
/// retrieved [TextChunk] list so fabricated chunk IDs or mismatched page
/// numbers can never appear as citations.
class CitationVerifier {
  const CitationVerifier();

  AiAnswerResult verifyJsonResponse({
    required String rawJson,
    required String documentId,
    required String documentTitle,
    required List<TextChunk> retrievedChunks,
  }) {
    final Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(_stripCodeFences(rawJson)) as Map<String, dynamic>;
    } catch (e) {
      throw AiException(
        'AI response was not valid structured JSON.',
        cause: e,
      );
    }

    final answer = (decoded['answer'] as String?)?.trim() ?? '';
    final claimedEvidence = (decoded['foundEvidence'] as bool?) ?? false;
    final evidenceNote = (decoded['evidenceNote'] as String?)?.trim();
    final rawCitations = decoded['citations'] as List<dynamic>? ?? const [];
    final rawFollowUps =
        decoded['followUpQuestions'] as List<dynamic>? ?? const [];

    final followUps = <String>[];
    final seenFollowUps = <String>{};
    for (final q in rawFollowUps) {
      final text = q.toString().trim();
      if (text.isEmpty || text.length > 90) continue;
      final key = text.toLowerCase();
      if (seenFollowUps.add(key)) {
        followUps.add(text);
        if (followUps.length >= 3) break;
      }
    }

    final chunkMap = {for (final c in retrievedChunks) c.id: c};
    final verified = <SourceReference>[];
    final seenChunkIds = <String>{};
    var discarded = 0;

    for (final item in rawCitations) {
      if (item is! Map) {
        discarded++;
        continue;
      }
      final chunkId = (item['chunkId'] as String?)?.trim() ?? '';
      final pageNumber = (item['pageNumber'] as num?)?.toInt();
      final quotedText = (item['quotedText'] as String?)?.trim() ?? '';

      final realChunk = chunkMap[chunkId];
      if (realChunk == null) {
        discarded++;
        continue;
      }
      if (pageNumber != null && pageNumber != realChunk.pageNumber) {
        discarded++;
        continue;
      }
      if (seenChunkIds.contains(chunkId)) continue;
      seenChunkIds.add(chunkId);

      final fallbackQuote = realChunk.content.length > 180
          ? '${realChunk.content.substring(0, 180).trim()}...'
          : realChunk.content;

      verified.add(
        SourceReference(
          documentId: documentId,
          documentTitle: documentTitle,
          pageNumber: realChunk.pageNumber,
          chunkId: realChunk.id,
          quotedText: quotedText.isNotEmpty ? quotedText : fallbackQuote,
          sectionTitle:
              (item['sectionTitle'] as String?)?.trim().isNotEmpty == true
                  ? (item['sectionTitle'] as String).trim()
                  : realChunk.sectionTitle,
          boundingBox: realChunk.boundingBox,
        ),
      );
    }

    final hasValidEvidence = claimedEvidence && verified.isNotEmpty;
    final resolvedAnswer = answer.isNotEmpty
        ? answer
        : 'I could not find supporting evidence for this question in the scanned document.';

    final resolvedNote = !hasValidEvidence && claimedEvidence && discarded > 0
        ? 'Unverified citations were removed because they did not match the scanned passages.'
        : evidenceNote;

    return AiAnswerResult(
      answer: hasValidEvidence
          ? resolvedAnswer
          : (answer.isNotEmpty && !claimedEvidence
              ? answer
              : 'I could not find enough supporting text in this document to answer that reliably.'),
      foundEvidence: hasValidEvidence,
      verifiedCitations: verified,
      followUpQuestions: followUps,
      evidenceNote: resolvedNote,
      discardedCitationCount: discarded,
    );
  }

  String _stripCodeFences(String raw) {
    final trimmed = raw.trim();
    if (trimmed.startsWith('```')) {
      return trimmed
          .replaceFirst(RegExp(r'^```(?:json)?\s*', caseSensitive: false), '')
          .replaceFirst(RegExp(r'\s*```$'), '')
          .trim();
    }
    return trimmed;
  }
}
