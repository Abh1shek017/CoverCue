import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/constants/app_constants.dart';
import '../core/providers/core_providers.dart';
import '../features/offline/data/sync_coordinator.dart';
import 'router/app_router.dart';
import 'theme/app_theme.dart';

class CoverCueApp extends ConsumerStatefulWidget {
  const CoverCueApp({super.key});

  @override
  ConsumerState<CoverCueApp> createState() => _CoverCueAppState();
}

class _CoverCueAppState extends ConsumerState<CoverCueApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Automatic sync attempt on app launch.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(syncCoordinatorProvider.notifier).triggerSync();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Automatic sync attempt whenever returning to foreground.
    if (state == AppLifecycleState.resumed) {
      ref.read(syncCoordinatorProvider.notifier).triggerSync();
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final router = ref.watch(appRouterProvider);

    // Automatic sync attempt when connectivity transitions from offline -> online.
    ref.listen<AsyncValue<bool>>(networkStatusProvider, (previous, next) {
      final wasOnline = previous?.value ?? false;
      final isOnline = next.value ?? false;
      if (!wasOnline && isOnline) {
        ref.read(syncCoordinatorProvider.notifier).triggerSync();
      }
    });

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
