import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../../ai_assistant/application/chat_controller.dart';
import '../../offline/application/offline_providers.dart';
import '../../offline/data/sync_coordinator.dart';
import '../../scanner/application/document_processing_controller.dart';
import '../data/demo_data_seeder.dart';
import '../domain/models/document_models.dart';

final demoDataSeederProvider = Provider<DemoDataSeeder>(
  (ref) => DemoDataSeeder(
    documentRepo: ref.watch(documentRepositoryProvider),
    fileStorage: ref.watch(fileStorageServiceProvider),
    chunker: ref.watch(textChunkerProvider),
  ),
);

/// Reactive document list state backing both Home Dashboard & Library.
class DocumentsNotifier extends Notifier<List<DocumentRecord>> {
  @override
  List<DocumentRecord> build() {
    ref.watch(documentsRevisionProvider);
    final storage = ref.watch(localStorageServiceProvider);
    if (!storage.isInitialized) return const [];
    return ref.read(documentRepositoryProvider).getAllDocuments();
  }

  void refresh() {
    final storage = ref.read(localStorageServiceProvider);
    if (!storage.isInitialized) {
      state = const [];
      return;
    }
    state = ref.read(documentRepositoryProvider).getAllDocuments();
  }

  Future<DocumentRecord> loadDemoPolicy() async {
    final doc = await ref.read(demoDataSeederProvider).seedDemoPolicy();
    refresh();
    return doc;
  }

  /// Safely deletes a document along with its local pages, chunks, media files,
  /// chat conversation, and any queued sync operations referencing it.
  Future<void> deleteDocument(String documentId) async {
    final chatRepo = ref.read(chatRepositoryProvider);
    final conversation = chatRepo.getLatestConversationForDocument(documentId);
    if (conversation != null) {
      await chatRepo.deleteConversation(conversation.id);
    }

    await ref.read(syncQueueRepositoryProvider).removeForDocument(documentId);
    await ref.read(documentRepositoryProvider).deleteDocument(documentId);
    await ref
        .read(fileStorageServiceProvider)
        .deleteDocumentDirectory(documentId);

    ref.read(syncCoordinatorProvider.notifier).refreshCounts();
    refresh();
  }
}

final documentsListProvider =
    NotifierProvider<DocumentsNotifier, List<DocumentRecord>>(
  DocumentsNotifier.new,
);
