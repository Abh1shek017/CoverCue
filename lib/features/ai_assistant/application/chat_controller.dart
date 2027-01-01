import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/providers/core_providers.dart';
import '../../../shared/models/enums.dart';
import '../../offline/application/offline_providers.dart';
import '../../offline/domain/models/sync_operation.dart';
import '../../scanner/application/document_processing_controller.dart';
import '../data/firebase_ai_repository.dart';
import '../data/hive_chat_repository.dart';
import '../data/local_passage_retriever.dart';
import '../domain/models/chat_models.dart';
import '../domain/repositories/ai_repository.dart';

final chatRepositoryProvider = Provider<HiveChatRepository>(
  (ref) => HiveChatRepository(ref.watch(localStorageServiceProvider)),
);

final passageRetrieverProvider = Provider<LocalPassageRetriever>(
  (ref) => const LocalPassageRetriever(),
);

final aiRepositoryProvider = Provider<AiRepository>(
  (ref) => FirebaseAiRepository(
    firebaseBootstrap: ref.watch(firebaseBootstrapProvider),
  ),
);

class DocumentChatState {
  const DocumentChatState({
    required this.documentId,
    this.conversation,
    this.messages = const [],
    this.isSending = false,
    this.errorMessage,
  });

  final String documentId;
  final ChatConversation? conversation;
  final List<ChatMessage> messages;
  final bool isSending;
  final String? errorMessage;

  DocumentChatState copyWith({
    ChatConversation? conversation,
    List<ChatMessage>? messages,
    bool? isSending,
    String? errorMessage,
    bool clearError = false,
  }) =>
      DocumentChatState(
        documentId: documentId,
        conversation: conversation ?? this.conversation,
        messages: messages ?? this.messages,
        isSending: isSending ?? this.isSending,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      );
}

class ChatController extends Notifier<Map<String, DocumentChatState>> {
  final _uuid = const Uuid();

  @override
  Map<String, DocumentChatState> build() => const {};

  DocumentChatState loadForDocument(String documentId) {
    final existing = state[documentId];
    if (existing != null) return existing;
    return reloadFromStorage(documentId);
  }

  /// Refreshes in-memory chat state from Hive CE (called after background sync).
  DocumentChatState reloadFromStorage(String documentId) {
    final storage = ref.read(localStorageServiceProvider);
    if (!storage.isInitialized) {
      final empty = DocumentChatState(documentId: documentId);
      state = {...state, documentId: empty};
      return empty;
    }

    final chatRepo = ref.read(chatRepositoryProvider);
    final conversation = chatRepo.getLatestConversationForDocument(documentId);
    final messages = conversation == null
        ? const <ChatMessage>[]
        : chatRepo.getMessages(conversation.id);

    final current = state[documentId];
    final loaded = DocumentChatState(
      documentId: documentId,
      conversation: conversation,
      messages: messages,
      isSending: current?.isSending ?? false,
    );
    state = {...state, documentId: loaded};
    return loaded;
  }

  Future<void> askQuestion({
    required String documentId,
    required String rawQuestion,
  }) async {
    final question = rawQuestion.trim();
    if (question.isEmpty) return;
    if (question.length > AppConstants.maxQuestionLength) {
      _setState(
        documentId,
        loadForDocument(documentId).copyWith(
          errorMessage:
              'Please keep questions under ${AppConstants.maxQuestionLength} characters.',
        ),
      );
      return;
    }

    final current = loadForDocument(documentId);
    if (current.isSending) return;

    final docRepo = ref.read(documentRepositoryProvider);
    final chatRepo = ref.read(chatRepositoryProvider);
    final doc = docRepo.getDocument(documentId);
    if (doc == null) {
      _setState(
        documentId,
        current.copyWith(errorMessage: 'Document not found locally.'),
      );
      return;
    }

    final now = DateTime.now();
    var conversation = current.conversation;
    if (conversation == null) {
      conversation = ChatConversation(
        id: _uuid.v4(),
        documentId: documentId,
        title: doc.title,
        createdAt: now,
        updatedAt: now,
      );
      await chatRepo.saveConversation(conversation);
    } else {
      conversation = conversation.copyWith(updatedAt: now);
      await chatRepo.saveConversation(conversation);
    }

    final reachable =
        await ref.read(connectivityServiceProvider).hasReachableInternet();

    final userMessageId = _uuid.v4();
    final userMessage = ChatMessage(
      id: userMessageId,
      conversationId: conversation.id,
      role: ChatRole.user,
      content: question,
      createdAt: now,
      status: reachable
          ? ChatMessageStatus.completed
          : ChatMessageStatus.queuedOffline,
    );
    await chatRepo.saveMessage(userMessage);

    final updatedMessages = [...current.messages, userMessage];
    _setState(
      documentId,
      current.copyWith(
        conversation: conversation,
        messages: updatedMessages,
        isSending: reachable,
        clearError: true,
      ),
    );

    if (!reachable) {
      // Persist queued question with deterministic idempotency key so
      // reconnect/launch/resume auto-sync runs it strictly once.
      await _enqueueOfflineQuestion(
        documentId: documentId,
        conversationId: conversation.id,
        userMessageId: userMessageId,
        question: question,
      );
      return;
    }

    await _executeAnswer(
      documentId: documentId,
      documentTitle: doc.title,
      conversationId: conversation.id,
      userMessageId: userMessageId,
      question: question,
    );
  }

  Future<void> retryMessage({
    required String documentId,
    required ChatMessage failedMessage,
  }) async {
    final doc = ref.read(documentRepositoryProvider).getDocument(documentId);
    final current = loadForDocument(documentId);
    if (doc == null || current.conversation == null || current.isSending) {
      return;
    }

    var question = failedMessage.content;
    var userMessageId = failedMessage.id;
    if (failedMessage.role == ChatRole.assistant) {
      final idx = current.messages.indexWhere((m) => m.id == failedMessage.id);
      if (idx > 0 && current.messages[idx - 1].role == ChatRole.user) {
        question = current.messages[idx - 1].content;
        userMessageId = current.messages[idx - 1].id;
      }
    }

    _setState(
      documentId,
      current.copyWith(isSending: true, clearError: true),
    );

    await _executeAnswer(
      documentId: documentId,
      documentTitle: doc.title,
      conversationId: current.conversation!.id,
      userMessageId: userMessageId,
      question: question,
      replaceMessageId:
          failedMessage.role == ChatRole.assistant ? failedMessage.id : null,
    );
  }

  Future<void> _executeAnswer({
    required String documentId,
    required String documentTitle,
    required String conversationId,
    required String userMessageId,
    required String question,
    String? replaceMessageId,
  }) async {
    final docRepo = ref.read(documentRepositoryProvider);
    final chatRepo = ref.read(chatRepositoryProvider);
    final queueRepo = ref.read(syncQueueRepositoryProvider);
    final cloudSync = ref.read(cloudSyncSourceProvider);
    final retriever = ref.read(passageRetrieverProvider);
    final ai = ref.read(aiRepositoryProvider);

    final chunks = docRepo.getChunks(documentId);
    final relevant = retriever.retrieve(query: question, chunks: chunks);
    final assistantId = replaceMessageId ?? 'ans_$userMessageId';

    try {
      final result = await ai.answerQuestion(
        documentId: documentId,
        documentTitle: documentTitle,
        question: question,
        retrievedChunks: relevant,
      );

      final assistantMessage = ChatMessage(
        id: assistantId,
        conversationId: conversationId,
        role: ChatRole.assistant,
        content: result.answer,
        createdAt: DateTime.now(),
        status: ChatMessageStatus.completed,
        sources: result.verifiedCitations,
        followUpQuestions: result.followUpQuestions,
        evidenceNote: result.evidenceNote,
      );
      await chatRepo.saveMessage(assistantMessage);
      _upsertLocalMessage(documentId, assistantMessage, isSending: false);

      if (cloudSync.isAvailable) {
        final now = DateTime.now();
        await queueRepo.enqueue(
          SyncOperation(
            id: 'sync_conv_$conversationId',
            operationType: SyncOperationType.upsertConversation,
            entityId: conversationId,
            payloadJson: jsonEncode({'documentId': documentId}),
            status: SyncOperationStatus.pending,
            createdAt: now,
          ),
        );
        await queueRepo.enqueue(
          SyncOperation(
            id: 'sync_msg_$userMessageId',
            operationType: SyncOperationType.upsertMessage,
            entityId: userMessageId,
            payloadJson: jsonEncode({
              'documentId': documentId,
              'conversationId': conversationId,
              'messageId': userMessageId,
            }),
            status: SyncOperationStatus.pending,
            createdAt: now,
          ),
        );
        await queueRepo.enqueue(
          SyncOperation(
            id: 'sync_msg_$assistantId',
            operationType: SyncOperationType.upsertMessage,
            entityId: assistantId,
            payloadJson: jsonEncode({
              'documentId': documentId,
              'conversationId': conversationId,
              'messageId': assistantId,
            }),
            status: SyncOperationStatus.pending,
            createdAt: now,
          ),
        );
      }
    } on NetworkException catch (e) {
      // Real network failure/timeout: honestly queue the user message for retry.
      final userMsg = chatRepo
          .getMessages(conversationId)
          .where((m) => m.id == userMessageId)
          .firstOrNull;
      if (userMsg != null) {
        final queued = userMsg.copyWith(
          status: ChatMessageStatus.queuedOffline,
          errorMessage: e.message,
        );
        await chatRepo.saveMessage(queued);
        _upsertLocalMessage(documentId, queued, isSending: false);
      }
      await _enqueueOfflineQuestion(
        documentId: documentId,
        conversationId: conversationId,
        userMessageId: userMessageId,
        question: question,
      );
    } on FirebaseNotConfiguredException catch (e) {
      final infoMessage = ChatMessage(
        id: assistantId,
        conversationId: conversationId,
        role: ChatRole.assistant,
        content: e.message,
        createdAt: DateTime.now(),
        status: ChatMessageStatus.failed,
        evidenceNote:
            'Local passage retrieval found ${relevant.length} relevant chunk${relevant.length == 1 ? '' : 's'} ready for Gemini.',
        errorMessage: e.message,
      );
      await chatRepo.saveMessage(infoMessage);
      _upsertLocalMessage(documentId, infoMessage, isSending: false);
    } catch (e) {
      final msg = e.toString().replaceFirst(RegExp(r'^[A-Za-z]+:\s*'), '');
      final errorMessage = ChatMessage(
        id: assistantId,
        conversationId: conversationId,
        role: ChatRole.assistant,
        content: 'Could not generate an answer right now.',
        createdAt: DateTime.now(),
        status: ChatMessageStatus.failed,
        errorMessage: msg,
      );
      await chatRepo.saveMessage(errorMessage);
      _upsertLocalMessage(documentId, errorMessage, isSending: false);
    }
  }

  Future<void> _enqueueOfflineQuestion({
    required String documentId,
    required String conversationId,
    required String userMessageId,
    required String question,
  }) async {
    await ref.read(syncQueueRepositoryProvider).enqueue(
          SyncOperation(
            id: 'sync_ai_$userMessageId',
            operationType: SyncOperationType.aiQuestion,
            entityId: userMessageId,
            payloadJson: jsonEncode({
              'documentId': documentId,
              'conversationId': conversationId,
              'userMessageId': userMessageId,
              'question': question,
            }),
            status: SyncOperationStatus.pending,
            createdAt: DateTime.now(),
          ),
        );
  }

  void _upsertLocalMessage(
    String documentId,
    ChatMessage message, {
    required bool isSending,
  }) {
    final current = loadForDocument(documentId);
    final list = List<ChatMessage>.from(current.messages);
    final idx = list.indexWhere((m) => m.id == message.id);
    if (idx >= 0) {
      list[idx] = message;
    } else {
      list.add(message);
    }
    _setState(
      documentId,
      current.copyWith(messages: list, isSending: isSending, clearError: true),
    );
  }

  void _setState(String documentId, DocumentChatState next) {
    state = {...state, documentId: next};
  }
}

final chatControllerProvider =
    NotifierProvider<ChatController, Map<String, DocumentChatState>>(
  ChatController.new,
);
