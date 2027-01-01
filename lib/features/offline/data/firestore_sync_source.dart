import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/errors/app_exception.dart';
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
///
/// Every write is bounded by a strict timeout because `cloud_firestore`'s
/// `.set()` otherwise waits indefinitely when the Firestore database hasn't
/// been created yet or the server is unreachable.
class FirestoreSyncSource implements CloudSyncSource {
  FirestoreSyncSource({
    required this._firebaseBootstrap,
    this._firestore,
    this.writeTimeout = const Duration(seconds: 8),
  });

  final FirebaseBootstrap _firebaseBootstrap;
  final FirebaseFirestore? _firestore;
  final Duration writeTimeout;

  FirebaseFirestore get _db => _firestore ?? FirebaseFirestore.instance;

  @override
  bool get isAvailable =>
      AppConstants.enableCloudBackup &&
      _firebaseBootstrap.isConfigured &&
      _firebaseBootstrap.isSignedIn;

  String get _uid {
    final uid = _firebaseBootstrap.currentUserId;
    if (uid == null || uid.isEmpty) {
      throw const CloudSyncConfigurationException(
        'Cloud backup requires an active Firebase session.',
      );
    }
    return uid;
  }

  Future<void> _guardedWrite(Future<void> Function() write) async {
    try {
      await write().timeout(writeTimeout);
    } on TimeoutException catch (e) {
      throw NetworkException(
        'Cloud backup timed out. Check Firestore setup or connection.',
        cause: e,
      );
    } on FirebaseException catch (e) {
      if (e.code == 'not-found' ||
          e.code == 'permission-denied' ||
          e.code == 'failed-precondition') {
        throw CloudSyncConfigurationException(
          'Firestore not ready (${e.code}). Data stays saved locally.',
          cause: e,
        );
      }
      throw NetworkException(
        e.message ?? 'Cloud backup failed (${e.code}).',
        cause: e,
      );
    }
  }

  @override
  Future<void> upsertDocument(DocumentRecord document) async {
    final data = document.toJson()
      // Never sync raw local device paths as authoritative cloud URLs.
      ..remove('filePath')
      ..remove('thumbnailPath')
      ..['updatedAtServer'] = FieldValue.serverTimestamp();

    await _guardedWrite(
      () => _db
          .collection('users')
          .doc(_uid)
          .collection('documents')
          .doc(document.id)
          .set(data, SetOptions(merge: true)),
    );
  }

  @override
  Future<void> upsertConversation(ChatConversation conversation) async {
    final data = conversation.toJson()
      ..['updatedAtServer'] = FieldValue.serverTimestamp();

    await _guardedWrite(
      () => _db
          .collection('users')
          .doc(_uid)
          .collection('conversations')
          .doc(conversation.id)
          .set(data, SetOptions(merge: true)),
    );
  }

  @override
  Future<void> upsertMessage({
    required String documentId,
    required ChatMessage message,
  }) async {
    final data = message.toJson()
      ..['documentId'] = documentId
      ..['updatedAtServer'] = FieldValue.serverTimestamp();

    await _guardedWrite(
      () => _db
          .collection('users')
          .doc(_uid)
          .collection('messages')
          .doc(message.id)
          .set(data, SetOptions(merge: true)),
    );
  }
}
