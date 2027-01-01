import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'core/providers/core_providers.dart';
import 'core/services/firebase_bootstrap.dart';
import 'core/services/local_storage_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final localStorageService = LocalStorageService();
  await localStorageService.init();

  final firebaseBootstrap = FirebaseBootstrap();
  await firebaseBootstrap.initialize();

  runApp(
    ProviderScope(
      overrides: [
        localStorageServiceProvider.overrideWithValue(localStorageService),
        firebaseBootstrapProvider.overrideWithValue(firebaseBootstrap),
      ],
      child: const CoverCueApp(),
    ),
  );
}
