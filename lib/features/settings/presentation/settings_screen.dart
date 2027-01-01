import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/widgets/covercue_backdrop.dart';
import '../../../core/widgets/covercue_button.dart';
import '../../../core/widgets/covercue_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_badge.dart';
import '../../documents/application/documents_controller.dart';
import '../../offline/data/sync_coordinator.dart';

/// Screen 9: Settings covering profile, Light/Dark/System theme selector,
/// Firebase & App Check status, local storage breakdown, sync controls,
/// demo data tools, and developer debug info.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  int? _mediaBytes;
  bool _loadingDemo = false;

  @override
  void initState() {
    super.initState();
    _loadStorageStats();
  }

  Future<void> _loadStorageStats() async {
    final bytes = await ref.read(fileStorageServiceProvider).totalMediaBytes();
    if (mounted) {
      setState(() => _mediaBytes = bytes);
    }
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  Future<void> _resetDemoPolicy() async {
    setState(() => _loadingDemo = true);
    try {
      await ref.read(documentsListProvider.notifier).loadDemoPolicy();
      await _loadStorageStats();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sample policy (COVERCUE-DEMO-001) refreshed.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _loadingDemo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final themeMode = ref.watch(themeModeProvider);
    final firebase = ref.watch(firebaseBootstrapProvider);
    final storage = ref.watch(localStorageServiceProvider);
    final syncState = ref.watch(syncCoordinatorProvider);
    final docs = ref.watch(documentsListProvider);
    final isOnline = ref.watch(networkStatusProvider).value ?? false;

    final userId = firebase.currentUserId ?? AppConstants.prefDemoUserId;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: CoverCueBackdrop(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.pagePadding),
            children: [
              // Profile Card
              CoverCueCard(
                variant: CoverCueCardVariant.heroSlab,
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: colors.highlight.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: colors.secondary.withValues(alpha: 0.45),
                        ),
                      ),
                      child: const Icon(
                        Icons.person_outline_rounded,
                        color: Colors.white,
                        size: 26,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Demo Agent',
                            style: textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            firebase.isSignedIn
                                ? 'Anonymous UID: ${userId.length > 14 ? '${userId.substring(0, 14)}…' : userId}'
                                : 'Local profile ($userId)',
                            style: textTheme.bodySmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.78),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader(title: 'Appearance'),
              const SizedBox(height: AppSpacing.sm),
              CoverCueCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Theme Mode', style: textTheme.titleSmall),
                    const SizedBox(height: AppSpacing.md),
                    SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.light,
                          label: Text('Light'),
                          icon: Icon(Icons.light_mode_outlined),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          label: Text('Dark'),
                          icon: Icon(Icons.dark_mode_outlined),
                        ),
                        ButtonSegment(
                          value: ThemeMode.system,
                          label: Text('System'),
                          icon: Icon(Icons.brightness_auto_outlined),
                        ),
                      ],
                      selected: {themeMode},
                      onSelectionChanged: (values) {
                        ref
                            .read(themeModeProvider.notifier)
                            .setThemeMode(values.first);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader(title: 'Sync & Cloud'),
              const SizedBox(height: AppSpacing.sm),
              CoverCueCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        StatusBadge(
                          label: isOnline ? 'Online' : 'Offline',
                          tone: isOnline
                              ? StatusBadgeTone.success
                              : StatusBadgeTone.warning,
                        ),
                        StatusBadge(
                          label: firebase.statusLabel,
                          tone: firebase.isConfigured
                              ? StatusBadgeTone.success
                              : StatusBadgeTone.info,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _SettingsRow(
                      label: 'Firebase Project',
                      value: firebase.projectId ?? 'Not linked',
                    ),
                    const Divider(height: AppSpacing.lg),
                    _SettingsRow(
                      label: 'App Check',
                      value: firebase.isAppCheckActivated
                          ? 'Active'
                          : 'Inactive',
                    ),
                    const Divider(height: AppSpacing.lg),
                    _SettingsRow(
                      label: 'Sync Queue',
                      value:
                          '${syncState.pendingCount} pending · ${syncState.failedCount} failed',
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    CoverCueButton(
                      label: syncState.isSyncing ? 'Syncing...' : 'Sync Now',
                      icon: Icons.sync_rounded,
                      isLoading: syncState.isSyncing,
                      variant: CoverCueButtonVariant.secondary,
                      onPressed: () => ref
                          .read(syncCoordinatorProvider.notifier)
                          .triggerSync(manual: true),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader(title: 'Local Storage'),
              const SizedBox(height: AppSpacing.sm),
              CoverCueCard(
                child: Column(
                  children: [
                    _SettingsRow(
                      label: 'Documents Saved',
                      value: '${docs.length}',
                    ),
                    const Divider(height: AppSpacing.lg),
                    _SettingsRow(
                      label: 'Scanned Images & Cache',
                      value: _mediaBytes == null
                          ? 'Calculating...'
                          : _formatBytes(_mediaBytes!),
                    ),
                    const Divider(height: AppSpacing.lg),
                    _SettingsRow(
                      label: 'Hive CE Boxes',
                      value: storage.isInitialized
                          ? '${AppConstants.allBoxes.length} open'
                          : 'Not initialized',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader(title: 'Demo & Developer Tools'),
              const SizedBox(height: AppSpacing.sm),
              CoverCueCard(
                child: Column(
                  children: [
                    CoverCueButton(
                      label: 'Load / Refresh Sample Policy',
                      icon: Icons.auto_stories_outlined,
                      isLoading: _loadingDemo,
                      variant: CoverCueButtonVariant.secondary,
                      onPressed: _resetDemoPolicy,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    CoverCueButton(
                      label: 'Preview Onboarding Flow',
                      icon: Icons.waving_hand_outlined,
                      variant: CoverCueButtonVariant.secondary,
                      onPressed: () => context.push(AppRoutes.onboarding),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader(title: 'About CoverCue'),
              const SizedBox(height: AppSpacing.sm),
              CoverCueCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppConstants.appName, style: textTheme.titleMedium),
                    if (AppConstants.appTagline.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(AppConstants.appTagline, style: textTheme.bodySmall),
                    ],
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Offline-first document intelligence workspace for insurance agents. Version 1.0.0.',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Expanded(child: Text(label, style: textTheme.bodySmall)),
        Text(
          value,
          style: textTheme.titleSmall?.copyWith(
            color: context.appColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
