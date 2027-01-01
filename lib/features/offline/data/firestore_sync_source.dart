import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/services/firebase_bootstrap.dart';
import '../../ai_assistant/domain/models/chat_models.dart';
import '../../documents/domain/models/document_models.dart';

/// Interface for optional cloud backup of metadata, conversations, and messages
/// (page images remain strictly local since `firebase_storage` is skipped in v1).
abstract interface class CloudSyncSource {
  bool get isAvailable;

  Future<void> upsertDocument(DocumentRecord document);
  Future<void> upsertConversation(ChatConversation conversation);
  Future<void> upsertMessage({
    required String documentId,
    required ChatMessage message,
  });
}

/// Firestore implementation scoped strictly under `/users/{uid}/...` to match
/// `firestore.rules`. Never activates unless Firebase is configured & signed in.
class FirestoreSyncSource implements CloudSyncSource {
  FirestoreSyncSource({
    required this._firebaseBootstrap,
    this._firestore,
  });

  final FirebaseBootstrap _firebaseBootstrap;
  final FirebaseFirestore? _firestore;

  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  @override
  bool get isAvailable =>
      _firebaseBootstrap.isConfigured && _firebaseBootstrap.isSignedIn;

  String get _uid {
    final uid = _firebaseBootstrap.currentUserId;
    if (uid == null || uid.isEmpty) {
      throw StateError('Cannot sync to Firestore without an authenticated user.');
    }
    return uid;
  }

  @override
  Future<void> upsertDocument(DocumentRecord document) async {
    final data = document.toJson()
      // Never sync raw local device paths as authoritative cloud URLs.
      ..remove('filePath')
      ..remove('thumbnailPath')
      ..['updatedAtServer'] = FieldValue.serverTimestamp();

    await _db
        .collection('users')
        .doc(_uid)
        .collection('documents')
        .doc(document.id)
        .set(data, SetOptions(merge: true));
  }

  @override
  Future<void> upsertConversation(ChatConversation conversation) async {
    final data = conversation.toJson()
      ..['updatedAtServer'] = FieldValue.serverTimestamp();

    await _db
        .collection('users')
        .doc(_uid)
        .collection('conversations')
        .doc(conversation.id)
        .set(data, SetOptions(merge: true));
  }

  @override
  Future<void> upsertMessage({
    required String documentId,
    required ChatMessage message,
  }) async {
    final data = message.toJson()
      ..['documentId'] = documentId
      ..['updatedAtServer'] = FieldValue.serverTimestamp();

    await _db
        .collection('users')
        .doc(_uid)
        .collection('messages')
        .doc(message.id)
        .set(data, SetOptions(merge: true));
  }
}
