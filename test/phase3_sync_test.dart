import 'dart:convert';
import 'dart:io';

import 'package:covercue/core/errors/app_exception.dart';
import 'package:covercue/core/services/connectivity_service.dart';
import 'package:covercue/core/services/local_storage_service.dart';
import 'package:covercue/features/ai_assistant/data/hive_chat_repository.dart';
import 'package:covercue/features/ai_assistant/data/local_passage_retriever.dart';
import 'package:covercue/features/ai_assistant/domain/models/chat_models.dart';
import 'package:covercue/features/ai_assistant/domain/repositories/ai_repository.dart';
import 'package:covercue/features/documents/data/hive_document_repository.dart';
import 'package:covercue/features/documents/domain/models/document_models.dart';
import 'package:covercue/features/offline/data/firestore_sync_source.dart';
import 'package:covercue/features/offline/data/hive_sync_queue_repository.dart';
import 'package:covercue/features/offline/data/sync_coordinator.dart';
import 'package:covercue/features/offline/domain/models/sync_operation.dart';
import 'package:covercue/shared/models/enums.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';

class _FakeConnectivity extends ConnectivityService {
  _FakeConnectivity({required this.online});
  bool online;

  @override
  Future<bool> hasNetworkInterface() async => online;

  @override
  Future<bool> hasReachableInternet({
    Duration timeout = const Duration(seconds: 3),
  }) async =>
      online;
}

class _FakeAiRepository implements AiRepository {
  int callCount = 0;

  @override
  Future<AiAnswerResult> answerQuestion({
    required String documentId,
    required String documentTitle,
    required String question,
    required List<TextChunk> retrievedChunks,
  }) async {
    callCount++;
    return AiAnswerResult(
      answer: 'Grounded answer for: $question',
      foundEvidence: true,
      verifiedCitations: [
        SourceReference(
          documentId: documentId,
          documentTitle: documentTitle,
          pageNumber: 1,
          chunkId: retrievedChunks.first.id,
          quotedText: retrievedChunks.first.content,
        ),
      ],
    );
  }
}

class _FakeCloudSync implements CloudSyncSource {
  _FakeCloudSync({this.available = true});

  bool available;
  bool shouldFail = false;
  final List<String> syncedDocIds = [];

  @override
  bool get isAvailable => available;

  @override
  Future<void> upsertDocument(DocumentRecord document) async {
    if (shouldFail) throw Exception('Simulated Firestore outage');
    syncedDocIds.add(document.id);
  }

  @override
  Future<void> upsertConversation(ChatConversation conversation) async {
    if (shouldFail) throw Exception('Simulated Firestore outage');
  }

  @override
  Future<void> upsertMessage({
    required String documentId,
    required ChatMessage message,
  }) async {
    if (shouldFail) throw Exception('Simulated Firestore outage');
  }
}

void main() {
  late Directory tempDir;
  late LocalStorageService storage;
  late HiveSyncQueueRepository queueRepo;
  late HiveDocumentRepository docRepo;
  late HiveChatRepository chatRepo;
  late _FakeConnectivity connectivity;
  late _FakeAiRepository aiRepo;
  late _FakeCloudSync cloudSync;
  late SyncEngine engine;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('covercue_phase3_test_');
    Hive.init(tempDir.path);
    storage = LocalStorageService();
    await storage.init(subDir: tempDir.path);

    queueRepo = HiveSyncQueueRepository(storage);
    docRepo = HiveDocumentRepository(storage);
    chatRepo = HiveChatRepository(storage);
    connectivity = _FakeConnectivity(online: false);
    aiRepo = _FakeAiRepository();
    cloudSync = _FakeCloudSync(available: true);

    engine = SyncEngine(
      queueRepo: queueRepo,
      documentRepo: docRepo,
      chatRepo: chatRepo,
      retriever: const LocalPassageRetriever(),
      aiRepo: aiRepo,
      cloudSync: cloudSync,
      connectivity: connectivity,
    );
  });

  tearDown(() async {
    await storage.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('exponential backoff grows and caps cleanly', () {
    expect(HiveSyncQueueRepository.backoffDuration(1), const Duration(seconds: 2));
    expect(HiveSyncQueueRepository.backoffDuration(2), const Duration(seconds: 4));
    expect(HiveSyncQueueRepository.backoffDuration(3), const Duration(seconds: 8));
    expect(HiveSyncQueueRepository.backoffDuration(4), const Duration(seconds: 16));
    expect(HiveSyncQueueRepository.backoffDuration(6), const Duration(seconds: 60));
  });

  test('completed operation cannot be overwritten by duplicate enqueue', () async {
    final op = SyncOperation(
      id: 'sync_ai_u1',
      operationType: SyncOperationType.aiQuestion,
      entityId: 'u1',
      payloadJson: '{}',
      status: SyncOperationStatus.pending,
      createdAt: DateTime.now(),
    );
    await queueRepo.enqueue(op);
    await queueRepo.markCompleted(op.id);

    await queueRepo.enqueue(op);
    expect(queueRepo.getById(op.id)?.status, SyncOperationStatus.completed);
  });

  test('queued offline AI question resolves strictly once with no duplicates',
      () async {
    final now = DateTime.now();
    await docRepo.saveDocument(
      DocumentRecord(
        id: 'd1',
        userId: 'u',
        title: 'Health Policy',
        filePath: '/tmp/p1.jpg',
        documentType: DocumentType.health,
        isDemoData: false,
        createdAt: now,
        updatedAt: now,
        processingStatus: ProcessingStatus.ready,
        syncStatus: SyncStatus.localOnly,
        pageCount: 1,
      ),
    );
    await docRepo.saveChunks('d1', const [
      TextChunk(
        id: 'd1_p1_c0',
        documentId: 'd1',
        pageNumber: 1,
        content: 'Sum insured is ₹5,00,000.',
        startOffset: 0,
        endOffset: 25,
      ),
    ]);
    await chatRepo.saveConversation(
      ChatConversation(
        id: 'conv1',
        documentId: 'd1',
        title: 'Health Policy',
        createdAt: now,
        updatedAt: now,
      ),
    );
    await chatRepo.saveMessage(
      ChatMessage(
        id: 'user_q1',
        conversationId: 'conv1',
        role: ChatRole.user,
        content: 'What is the sum insured?',
        createdAt: now,
        status: ChatMessageStatus.queuedOffline,
      ),
    );
    await queueRepo.enqueue(
      SyncOperation(
        id: SyncEngine.aiQuestionOpId('user_q1'),
        operationType: SyncOperationType.aiQuestion,
        entityId: 'user_q1',
        payloadJson: jsonEncode({
          'documentId': 'd1',
          'conversationId': 'conv1',
          'userMessageId': 'user_q1',
          'question': 'What is the sum insured?',
        }),
        status: SyncOperationStatus.inProgress, // Simulate interrupted crash!
        createdAt: now,
      ),
    );

    // Offline flush leaves op untouched.
    final offlineRun = await engine.flush();
    expect(offlineRun.isOffline, isTrue);
    expect(aiRepo.callCount, 0);

    // Reconnect: recovers interrupted op and resolves strictly once.
    connectivity.online = true;
    final onlineRun1 = await engine.flush();
    expect(onlineRun1.failedCount, 0);
    expect(aiRepo.callCount, 1);

    // Second flush must not generate a duplicate assistant message.
    await engine.flush(manual: true);
    expect(aiRepo.callCount, 1);

    final messages = chatRepo.getMessages('conv1');
    expect(messages.length, 2);
    expect(messages.first.status, ChatMessageStatus.completed);
    expect(messages.last.id, SyncEngine.deterministicAssistantId('user_q1'));
    expect(messages.last.sources.first.chunkId, 'd1_p1_c0');
  });

  test('failed Firestore sync preserves local document and succeeds on manual retry',
      () async {
    final now = DateTime.now();
    await docRepo.saveDocument(
      DocumentRecord(
        id: 'd2',
        userId: 'u',
        title: 'Auto Policy',
        filePath: '/tmp/auto.jpg',
        documentType: DocumentType.auto,
        isDemoData: false,
        createdAt: now,
        updatedAt: now,
        processingStatus: ProcessingStatus.ready,
        syncStatus: SyncStatus.pendingSync,
        pageCount: 2,
      ),
    );
    await queueRepo.enqueue(
      SyncOperation(
        id: 'sync_doc_d2',
        operationType: SyncOperationType.upsertDocument,
        entityId: 'd2',
        payloadJson: '{}',
        status: SyncOperationStatus.pending,
        createdAt: now,
      ),
    );

    connectivity.online = true;
    cloudSync.shouldFail = true;

    final failRun = await engine.flush();
    expect(failRun.failedCount, 1);
    final afterFail = docRepo.getDocument('d2');
    expect(afterFail, isNotNull); // Never deletes local data.
    expect(afterFail!.syncStatus, SyncStatus.syncFailed);

    // Manual retry ignores backoff and completes cleanly once cloud recovers.
    cloudSync.shouldFail = false;
    final retryRun = await engine.flush(manual: true);
    expect(retryRun.processedCount, 1);
    expect(retryRun.failedCount, 0);
    expect(docRepo.getDocument('d2')!.syncStatus, SyncStatus.synced);
    expect(cloudSync.syncedDocIds, ['d2']);
  });

  test('cancelAllActive removes pending and failed ops while preserving completed',
      () async {
    final now = DateTime.now();
    await queueRepo.enqueue(
      SyncOperation(
        id: 'op_done',
        operationType: SyncOperationType.upsertDocument,
        entityId: 'd_done',
        payloadJson: '{}',
        status: SyncOperationStatus.completed,
        createdAt: now,
      ),
    );
    await queueRepo.enqueue(
      SyncOperation(
        id: 'op_pending',
        operationType: SyncOperationType.upsertDocument,
        entityId: 'd_pending',
        payloadJson: '{}',
        status: SyncOperationStatus.pending,
        createdAt: now,
      ),
    );
    await queueRepo.enqueue(
      SyncOperation(
        id: 'op_doc_ai',
        operationType: SyncOperationType.aiQuestion,
        entityId: 'u_msg',
        payloadJson: '{"documentId":"d_delete","question":"q"}',
        status: SyncOperationStatus.failed,
        createdAt: now,
      ),
    );

    await queueRepo.removeForDocument('d_delete');
    expect(queueRepo.getById('op_doc_ai'), isNull);
    expect(queueRepo.getById('op_pending'), isNotNull);

    await queueRepo.cancelAllActive();
    expect(queueRepo.getById('op_pending'), isNull);
    expect(queueRepo.getById('op_done')?.status, SyncOperationStatus.completed);
  });

  test('CloudSyncConfigurationException stops automatic retry loops', () async {
    final now = DateTime.now();
    await docRepo.saveDocument(
      DocumentRecord(
        id: 'd_cfg',
        userId: 'u',
        title: 'Home Policy',
        filePath: '/tmp/home.jpg',
        documentType: DocumentType.home,
        isDemoData: false,
        createdAt: now,
        updatedAt: now,
        processingStatus: ProcessingStatus.ready,
        syncStatus: SyncStatus.pendingSync,
        pageCount: 1,
      ),
    );
    await queueRepo.enqueue(
      SyncOperation(
        id: 'sync_doc_d_cfg',
        operationType: SyncOperationType.upsertDocument,
        entityId: 'd_cfg',
        payloadJson: '{}',
        status: SyncOperationStatus.pending,
        createdAt: now,
      ),
    );

    final cfgEngine = SyncEngine(
      queueRepo: queueRepo,
      documentRepo: docRepo,
      chatRepo: chatRepo,
      retriever: const LocalPassageRetriever(),
      aiRepo: aiRepo,
      cloudSync: _FailingConfigCloudSync(),
      connectivity: _FakeConnectivity(online: true),
    );

    final summary = await cfgEngine.flush();
    expect(summary.failedCount, 1);
    final op = queueRepo.getById('sync_doc_d_cfg');
    expect(op?.status, SyncOperationStatus.failed);
    expect(op?.retryCount, HiveSyncQueueRepository.defaultMaxRetries);
    expect(queueRepo.getEligible(), isEmpty);
    expect(docRepo.getDocument('d_cfg'), isNotNull);
  });
}

class _FailingConfigCloudSync implements CloudSyncSource {
  @override
  bool get isAvailable => true;

  @override
  Future<void> upsertDocument(DocumentRecord document) async {
    throw const CloudSyncConfigurationException(
      'Firestore not ready (not-found). Data stays saved locally.',
    );
  }

  @override
  Future<void> upsertConversation(ChatConversation conversation) async {}

  @override
  Future<void> upsertMessage({
    required String documentId,
    required ChatMessage message,
  }) async {}
}
