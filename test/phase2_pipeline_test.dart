import 'dart:convert';

import 'package:covercue/features/ai_assistant/data/citation_verifier.dart';
import 'package:covercue/features/ai_assistant/data/local_passage_retriever.dart';
import 'package:covercue/features/ai_assistant/domain/models/chat_models.dart';
import 'package:covercue/features/documents/domain/models/document_models.dart';
import 'package:covercue/features/documents/presentation/document_detail_screen.dart';
import 'package:covercue/features/offline/domain/models/sync_operation.dart';
import 'package:covercue/features/scanner/data/text_chunker.dart';
import 'package:covercue/shared/models/enums.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TextChunker', () {
    test('preserves section headings, page numbers, and merged bounding boxes',
        () {
      const chunker = TextChunker(maxCharsPerChunk: 240, overlapLines: 1);
      final page = DocumentPage(
        id: 'doc1_p2',
        documentId: 'doc1',
        pageNumber: 2,
        imagePath: '/tmp/p2.jpg',
        thumbnailPath: '/tmp/t2.png',
        imageWidth: 1000,
        imageHeight: 1400,
        extractedText: '',
        ocrBlocks: const [
          OcrLineBox(
            text: 'COVERAGE SUMMARY',
            boundingBox: [0.10, 0.08, 0.14, 0.60],
            isBlockHeading: true,
          ),
          OcrLineBox(
            text: 'Accidental Death Benefit: Rs 10,00,000 payable to nominee.',
            boundingBox: [0.16, 0.08, 0.20, 0.85],
          ),
          OcrLineBox(
            text: 'Policy Expiry Date: 31 December 2027.',
            boundingBox: [0.22, 0.08, 0.26, 0.72],
          ),
        ],
      );

      final chunks = chunker.chunkPage(documentId: 'doc1', page: page);
      expect(chunks.length, 1);
      expect(chunks.first.pageNumber, 2);
      expect(chunks.first.sectionTitle, 'COVERAGE SUMMARY');
      expect(chunks.first.boundingBox, [0.10, 0.08, 0.26, 0.85]);
      expect(chunks.first.endOffset, greaterThan(chunks.first.startOffset));
    });

    test('splits distant footer lines into a separate chunk', () {
      const chunker = TextChunker(maxCharsPerChunk: 520, overlapLines: 1);
      final page = DocumentPage(
        id: 'doc1_p1',
        documentId: 'doc1',
        pageNumber: 1,
        imagePath: '/tmp/p1.jpg',
        thumbnailPath: '/tmp/t1.png',
        imageWidth: 900,
        imageHeight: 1260,
        extractedText: '',
        ocrBlocks: const [
          OcrLineBox(
            text: 'KEY COVERAGE LIMITS',
            boundingBox: [0.40, 0.07, 0.43, 0.50],
            isBlockHeading: true,
          ),
          OcrLineBox(
            text: 'Accidental Death Benefit: ₹10,00,000 payable to nominee.',
            boundingBox: [0.45, 0.07, 0.48, 0.85],
          ),
          OcrLineBox(
            text: 'Fictional sample created by CoverCue · Page 1 of 3',
            boundingBox: [0.92, 0.07, 0.95, 0.60],
          ),
        ],
      );

      final chunks = chunker.chunkPage(documentId: 'doc1', page: page);
      expect(chunks.length, 2);
      expect(chunks.first.content, isNot(contains('Page 1 of 3')));
      expect(chunks.last.content, contains('Page 1 of 3'));
    });

    test('resolveHighlightBoxes matches only the cited OCR line', () {
      const page = DocumentPage(
        id: 'doc1_p1',
        documentId: 'doc1',
        pageNumber: 1,
        imagePath: '/tmp/p1.jpg',
        thumbnailPath: '/tmp/t1.png',
        imageWidth: 900,
        imageHeight: 1260,
        extractedText: '',
        ocrBlocks: [
          OcrLineBox(
            text: 'KEY COVERAGE LIMITS',
            boundingBox: [0.40, 0.07, 0.43, 0.50],
            isBlockHeading: true,
          ),
          OcrLineBox(
            text: 'Accidental Death Benefit: ₹10,00,000 payable to nominee.',
            boundingBox: [0.45, 0.07, 0.48, 0.85],
          ),
          OcrLineBox(
            text: 'Fictional sample created by CoverCue · Page 1 of 3',
            boundingBox: [0.92, 0.07, 0.95, 0.60],
          ),
        ],
      );

      final boxes = resolveHighlightBoxes(
        page: page,
        quote: 'Accidental Death Benefit: ₹10,00,000 payable to nominee.',
      );
      expect(boxes, [
        [0.45, 0.07, 0.48, 0.85],
      ]);
    });
  });

  group('LocalPassageRetriever', () {
    test('ranks matching numeric and policy coverage passage first', () {
      const retriever = LocalPassageRetriever();
      final chunks = [
        for (var i = 0; i < 8; i++)
          TextChunk(
            id: 'c$i',
            documentId: 'doc1',
            pageNumber: i + 1,
            content: i == 5
                ? 'Accidental Death Benefit is ₹10,00,000 under Section 4.'
                : 'General policy definitions and administrative notice item $i.',
            startOffset: 0,
            endOffset: 50,
            sectionTitle: i == 5 ? 'BENEFITS' : 'GENERAL',
          ),
      ];

      final results = retriever.retrieve(
        query: 'What is the accidental death benefit amount?',
        chunks: chunks,
        topK: 3,
      );

      expect(results, isNotEmpty);
      expect(results.first.id, 'c5');
    });
  });

  group('CitationVerifier', () {
    const retrieved = [
      TextChunk(
        id: 'doc1_p2_c0',
        documentId: 'doc1',
        pageNumber: 2,
        content: 'Accidental Death Benefit: ₹10,00,000.',
        startOffset: 0,
        endOffset: 38,
        sectionTitle: 'BENEFITS',
        boundingBox: [0.1, 0.1, 0.2, 0.9],
      ),
    ];

    test('accepts valid citation and rejects fabricated chunkId/page mismatch',
        () {
      const verifier = CitationVerifier();
      final raw = '''
```json
${jsonEncode({
        'answer': 'The accidental death benefit is ₹10,00,000.',
        'foundEvidence': true,
        'evidenceNote': 'Directly stated on page 2.',
        'citations': [
          {
            'chunkId': 'doc1_p2_c0',
            'pageNumber': 2,
            'quotedText': 'Accidental Death Benefit: ₹10,00,000.',
          },
          {
            'chunkId': 'fake_chunk_99',
            'pageNumber': 4,
            'quotedText': 'Hallucinated text',
          },
          {
            'chunkId': 'doc1_p2_c0',
            'pageNumber': 9,
            'quotedText': 'Wrong page number',
          },
        ],
      })}
```
''';

      final result = verifier.verifyJsonResponse(
        rawJson: raw,
        documentId: 'doc1',
        documentTitle: 'Health Policy',
        retrievedChunks: retrieved,
      );

      expect(result.foundEvidence, isTrue);
      expect(result.verifiedCitations.length, 1);
      expect(result.discardedCitationCount, 2);
      expect(result.verifiedCitations.first.chunkId, 'doc1_p2_c0');
      expect(result.verifiedCitations.first.boundingBox, [0.1, 0.1, 0.2, 0.9]);
    });

    test('sets foundEvidence false when all citations are fabricated', () {
      const verifier = CitationVerifier();
      final raw = jsonEncode({
        'answer': 'Covered worldwide.',
        'foundEvidence': true,
        'citations': [
          {'chunkId': 'does_not_exist', 'pageNumber': 1, 'quotedText': 'Nope'},
        ],
      });

      final result = verifier.verifyJsonResponse(
        rawJson: raw,
        documentId: 'doc1',
        documentTitle: 'Health Policy',
        retrievedChunks: retrieved,
      );

      expect(result.foundEvidence, isFalse);
      expect(result.verifiedCitations, isEmpty);
      expect(result.discardedCitationCount, 1);
    });

    test('parses, deduplicates, and caps followUpQuestions at 3', () {
      const verifier = CitationVerifier();
      final raw = jsonEncode({
        'answer': 'Accidental death benefit is ₹10,00,000.',
        'foundEvidence': true,
        'followUpQuestions': [
          'What exclusions apply?',
          'what exclusions apply?',
          'How do I file a claim?',
          'When does it expire?',
          'Extra fourth question',
        ],
        'citations': [
          {
            'chunkId': 'doc1_p2_c0',
            'pageNumber': 2,
            'quotedText': 'Accidental Death Benefit: ₹10,00,000.',
          },
        ],
      });

      final result = verifier.verifyJsonResponse(
        rawJson: raw,
        documentId: 'doc1',
        documentTitle: 'Health Policy',
        retrievedChunks: retrieved,
      );

      expect(result.followUpQuestions, [
        'What exclusions apply?',
        'How do I file a claim?',
        'When does it expire?',
      ]);
    });
  });

  group('Model serialization', () {
    test('round-trips DocumentRecord, ChatMessage, and SyncOperation', () {
      final now = DateTime.parse('2027-01-01T12:00:00.000Z');
      final doc = DocumentRecord(
        id: 'd1',
        userId: 'local_demo_agent',
        title: 'Demo Policy',
        filePath: '/tmp/p1.jpg',
        thumbnailPath: '/tmp/t1.png',
        documentType: DocumentType.health,
        isDemoData: true,
        createdAt: now,
        updatedAt: now,
        processingStatus: ProcessingStatus.ready,
        syncStatus: SyncStatus.localOnly,
        pageCount: 2,
      );
      final restoredDoc = DocumentRecord.fromJson(doc.toJson());
      expect(restoredDoc.id, doc.id);
      expect(restoredDoc.processingStatus, ProcessingStatus.ready);
      expect(restoredDoc.isDemoData, isTrue);

      final message = ChatMessage(
        id: 'm1',
        conversationId: 'conv1',
        role: ChatRole.assistant,
        content: 'Covered.',
        createdAt: now,
        status: ChatMessageStatus.completed,
        sources: const [
          SourceReference(
            documentId: 'd1',
            documentTitle: 'Demo Policy',
            pageNumber: 2,
            chunkId: 'c1',
            quotedText: 'Exact quote',
            boundingBox: [0.1, 0.2, 0.3, 0.8],
          ),
        ],
      );
      final restoredMsg = ChatMessage.fromJson(message.toJson());
      expect(restoredMsg.sources.first.chunkId, 'c1');
      expect(restoredMsg.sources.first.boundingBox, [0.1, 0.2, 0.3, 0.8]);

      final op = SyncOperation(
        id: 'op1',
        operationType: SyncOperationType.aiQuestion,
        entityId: 'm1',
        payloadJson: '{"q":"limit?"}',
        status: SyncOperationStatus.pending,
        createdAt: now,
      );
      final restoredOp = SyncOperation.fromJson(op.toJson());
      expect(restoredOp.operationType, SyncOperationType.aiQuestion);
      expect(restoredOp.status, SyncOperationStatus.pending);
    });
  });
}
