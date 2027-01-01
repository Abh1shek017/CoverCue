import '../../../core/constants/app_constants.dart';
import '../../../core/services/local_storage_service.dart';
import '../domain/models/chat_models.dart';

class HiveChatRepository {
  HiveChatRepository(this._storage);

  final LocalStorageService _storage;

  ChatConversation? getLatestConversationForDocument(String documentId) {
    final box = _storage.box(AppConstants.boxConversations);
    final items = box.values
        .whereType<Map>()
        .where((m) => m['documentId'] == documentId)
        .map((m) => ChatConversation.fromJson(Map<String, dynamic>.from(m)))
        .toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return items.isEmpty ? null : items.first;
  }

  Future<void> saveConversation(ChatConversation conversation) async {
    await _storage
        .box(AppConstants.boxConversations)
        .put(conversation.id, conversation.toJson());
  }

  List<ChatMessage> getMessages(String conversationId) {
    final box = _storage.box(AppConstants.boxMessages);
    final messages = box.values
        .whereType<Map>()
        .where((m) => m['conversationId'] == conversationId)
        .map((m) => ChatMessage.fromJson(Map<String, dynamic>.from(m)))
        .toList()
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return messages;
  }

  Future<void> saveMessage(ChatMessage message) async {
    await _storage
        .box(AppConstants.boxMessages)
        .put(message.id, message.toJson());
  }

  Future<void> deleteConversation(String conversationId) async {
    await _storage.box(AppConstants.boxConversations).delete(conversationId);
    final msgBox = _storage.box(AppConstants.boxMessages);
    final keys = msgBox.keys.where((key) {
      final raw = msgBox.get(key);
      return raw is Map && raw['conversationId'] == conversationId;
    }).toList();
    if (keys.isNotEmpty) {
      await msgBox.deleteAll(keys);
    }
  }
}
