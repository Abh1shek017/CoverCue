import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/core_providers.dart';
import '../data/firestore_sync_source.dart';
import '../data/hive_sync_queue_repository.dart';

final syncQueueRepositoryProvider = Provider<HiveSyncQueueRepository>(
  (ref) => HiveSyncQueueRepository(ref.watch(localStorageServiceProvider)),
);

final cloudSyncSourceProvider = Provider<CloudSyncSource>(
  (ref) => FirestoreSyncSource(
    firebaseBootstrap: ref.watch(firebaseBootstrapProvider),
  ),
);
