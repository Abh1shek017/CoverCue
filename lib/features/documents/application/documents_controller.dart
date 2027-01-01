import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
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

  Future<void> deleteDocument(String documentId) async {
    await ref.read(documentRepositoryProvider).deleteDocument(documentId);
    await ref.read(fileStorageServiceProvider).deleteDocumentDirectory(documentId);
    refresh();
  }
}

final documentsListProvider =
    NotifierProvider<DocumentsNotifier, List<DocumentRecord>>(
  DocumentsNotifier.new,
);
