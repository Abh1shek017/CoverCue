import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/services/connectivity_service.dart';
import '../../../shared/models/enums.dart';
import '../../ai_assistant/application/chat_controller.dart';
import '../../ai_assistant/data/hive_chat_repository.dart';
import '../../ai_assistant/data/local_passage_retriever.dart';
import '../../ai_assistant/domain/models/chat_models.dart';
import '../../ai_assistant/domain/repositories/ai_repository.dart';
import '../../documents/data/hive_document_repository.dart';
import '../../scanner/application/document_processing_controller.dart';
import '../application/offline_providers.dart';
import '../domain/models/sync_operation.dart';
import 'firestore_sync_source.dart';
import 'hive_sync_queue_repository.dart';

class SyncCoordinatorState {
  const SyncCoordinatorState({
    this.isSyncing = false,
    this.isOffline = false,
    this.pendingCount = 0,
    this.failedCount = 0,
    this.lastSyncedAt,
    this.lastError,
  });

  final bool isSyncing;
  final bool isOffline;
  final int pendingCount;
  final int failedCount;
  final DateTime? lastSyncedAt;
  final String? lastError;

  bool get hasPendingWork => pendingCount > 0 || failedCount > 0;

  SyncCoordinatorState copyWith({
    bool? isSyncing,
    bool? isOffline,
    int? pendingCount,
    int? failedCount,
    DateTime? lastSyncedAt,
    String? lastError,
    bool clearError = false,
  }) =>
      SyncCoordinatorState(
        isSyncing: isSyncing ?? this.isSyncing,
        isOffline: isOffline ?? this.isOffline,
        pendingCount: pendingCount ?? this.pendingCount,
        failedCount: failedCount ?? this.failedCount,
        lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
        lastError: clearError ? null : (lastError ?? this.lastError),
      );
}

/// Pure orchestration engine testable independently of Flutter widgets.
class SyncEngine {
  SyncEngine({
    required this.queueRepo,
    required this.documentRepo,
    required this.chatRepo,
    required this.retriever,
    required this.aiRepo,
    required this.cloudSync,
    required this.connectivity,
    this.onDocumentChatUpdated,
  });

  final HiveSyncQueueRepository queueRepo;
  final HiveDocumentRepository documentRepo;
  final HiveChatRepository chatRepo;
  final LocalPassageRetriever retriever;
  final AiRepository aiRepo;
  final CloudSyncSource cloudSync;
  final ConnectivityService connectivity;
  final void Function(String documentId)? onDocumentChatUpdated;

  bool _isRunning = false;

  static String deterministicAssistantId(String userMessageId) =>
      'ans_$userMessageId';

  static String aiQuestionOpId(String userMessageId) =>
      'sync_ai_$userMessageId';

  /// Processes eligible queue operations strictly once per idempotency key.
  Future<SyncRunSummary> flush({bool manual = false}) async {
    if (_isRunning) {
      return const SyncRunSummary(skippedAlreadyRunning: true);
    }
    _isRunning = true;

    var processed = 0;
    var failed = 0;
    String? lastError;

    try {
      await queueRepo.recoverInterruptedOperations();

      final reachable = await connectivity.hasReachableInternet();
      if (!reachable) {
        return const SyncRunSummary(isOffline: true);
      }

      final ops = queueRepo.getEligible(ignoreBackoff: manual);
      for (final op in ops) {
        final ok = await _processOperation(op, onError: (e) => lastError = e);
        if (ok) {
          processed++;
        } else {
          failed++;
        }
      }

      await queueRepo.pruneCompleted();
      return SyncRunSummary(
        processedCount: processed,
        failedCount: failed,
        lastError: lastError,
      );
    } finally {
      _isRunning = false;
    }
  }

  Future<bool> _processOperation(
    SyncOperation op, {
    required void Function(String error) onError,
  }) async {
    await queueRepo.markInProgress(op.id);
    try {
      final payload =
          jsonDecode(op.payloadJson) as Map<String, dynamic>? ?? const {};

      switch (op.operationType) {
        case SyncOperationType.aiQuestion:
          await _processAiQuestion(payload);
        case SyncOperationType.upsertDocument:
          await _processUpsertDocument(op.entityId);
        case SyncOperationType.upsertConversation:
          await _processUpsertConversation(payload);
        case SyncOperationType.upsertMessage:
          await _processUpsertMessage(payload);
      }

      await queueRepo.markCompleted(op.id);
      return true;
    } catch (e) {
      final msg = e.toString().replaceFirst(RegExp(r'^[A-Za-z]+:\s*'), '');
      await queueRepo.markFailed(op.id, msg);
      onError(msg);

      if (op.operationType == SyncOperationType.upsertDocument) {
        final doc = documentRepo.getDocument(op.entityId);
        if (doc != null) {
          await documentRepo.saveDocument(
            doc.copyWith(
              syncStatus: SyncStatus.syncFailed,
              updatedAt: DateTime.now(),
            ),
          );
        }
      }
      return false;
    }
  }

  Future<void> _processAiQuestion(Map<String, dynamic> payload) async {
    final documentId = (payload['documentId'] as String?) ?? '';
    final conversationId = (payload['conversationId'] as String?) ?? '';
    final userMessageId = (payload['userMessageId'] as String?) ?? '';
    final question = (payload['question'] as String?) ?? '';

    if (documentId.isEmpty ||
        conversationId.isEmpty ||
        userMessageId.isEmpty ||
        question.isEmpty) {
      throw const StorageException('Queued AI question payload is incomplete.');
    }

    final doc = documentRepo.getDocument(documentId);
    if (doc == null) {
      throw const StorageException(
        'Document was deleted before the queued question could run.',
      );
    }

    final existingMessages = chatRepo.getMessages(conversationId);
    final assistantId = deterministicAssistantId(userMessageId);

    // Prevent duplicate assistant messages if this op already produced a reply.
    final alreadyAnswered = existingMessages.any(
      (m) => m.id == assistantId && m.status == ChatMessageStatus.completed,
    );
    if (alreadyAnswered) {
      final userMsg = existingMessages
          .where((m) => m.id == userMessageId)
          .firstOrNull;
      if (userMsg != null && userMsg.status != ChatMessageStatus.completed) {
        await chatRepo.saveMessage(
          userMsg.copyWith(status: ChatMessageStatus.completed),
        );
      }
      onDocumentChatUpdated?.call(documentId);
      return;
    }

    final chunks = documentRepo.getChunks(documentId);
    final relevant = retriever.retrieve(query: question, chunks: chunks);
    final result = await aiRepo.answerQuestion(
      documentId: documentId,
      documentTitle: doc.title,
      question: question,
      retrievedChunks: relevant,
    );

    final userMsg = existingMessages
        .where((m) => m.id == userMessageId)
        .firstOrNull;
    if (userMsg != null) {
      await chatRepo.saveMessage(
        userMsg.copyWith(
          status: ChatMessageStatus.completed,
          clearError: true,
        ),
      );
    }

    final assistantMsg = ChatMessage(
      id: assistantId,
      conversationId: conversationId,
      role: ChatRole.assistant,
      content: result.answer,
      createdAt: DateTime.now(),
      status: ChatMessageStatus.completed,
      sources: result.verifiedCitations,
      evidenceNote: result.evidenceNote,
    );
    await chatRepo.saveMessage(assistantMsg);

    // Optionally mirror to Firestore backup if configured & signed in.
    if (cloudSync.isAvailable) {
      if (userMsg != null) {
        await queueRepo.enqueue(
          SyncOperation(
            id: 'sync_msg_${userMsg.id}',
            operationType: SyncOperationType.upsertMessage,
            entityId: userMsg.id,
            payloadJson: jsonEncode({
              'documentId': documentId,
              'conversationId': conversationId,
              'messageId': userMsg.id,
            }),
            status: SyncOperationStatus.pending,
            createdAt: DateTime.now(),
          ),
        );
      }
      await queueRepo.enqueue(
        SyncOperation(
          id: 'sync_msg_${assistantMsg.id}',
          operationType: SyncOperationType.upsertMessage,
          entityId: assistantMsg.id,
          payloadJson: jsonEncode({
            'documentId': documentId,
            'conversationId': conversationId,
            'messageId': assistantMsg.id,
          }),
          status: SyncOperationStatus.pending,
          createdAt: DateTime.now(),
        ),
      );
    }

    onDocumentChatUpdated?.call(documentId);
  }

  Future<void> _processUpsertDocument(String documentId) async {
    if (!cloudSync.isAvailable) return;
    final doc = documentRepo.getDocument(documentId);
    if (doc == null) return;
    await cloudSync.upsertDocument(doc);
    await documentRepo.saveDocument(
      doc.copyWith(syncStatus: SyncStatus.synced, updatedAt: DateTime.now()),
    );
  }

  Future<void> _processUpsertConversation(Map<String, dynamic> payload) async {
    if (!cloudSync.isAvailable) return;
    final documentId = (payload['documentId'] as String?) ?? '';
    final conversation = chatRepo.getLatestConversationForDocument(documentId);
    if (conversation == null) return;
    await cloudSync.upsertConversation(conversation);
  }

  Future<void> _processUpsertMessage(Map<String, dynamic> payload) async {
    if (!cloudSync.isAvailable) return;
    final documentId = (payload['documentId'] as String?) ?? '';
    final conversationId = (payload['conversationId'] as String?) ?? '';
    final messageId = (payload['messageId'] as String?) ?? '';
    final message = chatRepo
        .getMessages(conversationId)
        .where((m) => m.id == messageId)
        .firstOrNull;
    if (message == null) return;
    await cloudSync.upsertMessage(documentId: documentId, message: message);
  }
}

class SyncRunSummary {
  const SyncRunSummary({
    this.processedCount = 0,
    this.failedCount = 0,
    this.isOffline = false,
    this.skippedAlreadyRunning = false,
    this.lastError,
  });

  final int processedCount;
  final int failedCount;
  final bool isOffline;
  final bool skippedAlreadyRunning;
  final String? lastError;
}

class SyncCoordinatorNotifier extends Notifier<SyncCoordinatorState> {
  late final SyncEngine _engine;

  @override
  SyncCoordinatorState build() {
    _engine = SyncEngine(
      queueRepo: ref.watch(syncQueueRepositoryProvider),
      documentRepo: ref.watch(documentRepositoryProvider),
      chatRepo: ref.watch(chatRepositoryProvider),
      retriever: ref.watch(passageRetrieverProvider),
      aiRepo: ref.watch(aiRepositoryProvider),
      cloudSync: ref.watch(cloudSyncSourceProvider),
      connectivity: ref.watch(connectivityServiceProvider),
      onDocumentChatUpdated: (docId) {
        ref.read(chatControllerProvider.notifier).reloadFromStorage(docId);
      },
    );
    return _computeCounts(const SyncCoordinatorState());
  }

  SyncCoordinatorState _computeCounts(SyncCoordinatorState current) {
    final storage = ref.read(localStorageServiceProvider);
    if (!storage.isInitialized) return current;
    final all = ref.read(syncQueueRepositoryProvider).getAll();
    final pending = all
        .where(
          (op) =>
              op.status == SyncOperationStatus.pending ||
              op.status == SyncOperationStatus.inProgress,
        )
        .length;
    final failed =
        all.where((op) => op.status == SyncOperationStatus.failed).length;
    return current.copyWith(pendingCount: pending, failedCount: failed);
  }

  void refreshCounts() {
    state = _computeCounts(state);
  }

  Future<void> triggerSync({bool manual = false}) async {
    final storage = ref.read(localStorageServiceProvider);
    if (!storage.isInitialized || state.isSyncing) return;

    if (manual) {
      final queue = ref.read(syncQueueRepositoryProvider);
      for (final op in queue.getAll()) {
        if (op.status == SyncOperationStatus.failed) {
          await queue.resetForManualRetry(op.id);
        }
      }
    }

    state = _computeCounts(state).copyWith(isSyncing: true, clearError: true);
    final summary = await _engine.flush(manual: manual);

    if (summary.skippedAlreadyRunning) {
      return;
    }

    state = _computeCounts(state).copyWith(
      isSyncing: false,
      isOffline: summary.isOffline,
      lastSyncedAt: summary.processedCount > 0 ? DateTime.now() : state.lastSyncedAt,
      lastError: summary.lastError,
      clearError: summary.lastError == null,
    );
  }
}

final syncCoordinatorProvider =
    NotifierProvider<SyncCoordinatorNotifier, SyncCoordinatorState>(
  SyncCoordinatorNotifier.new,
);
