import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';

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

/// Screen 9: Clean user-facing Settings covering profile, theme selector,
/// local storage usage breakdown, demo tools, and About CoverCue.
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  int? _mediaBytes;
  bool _loadingDemo = false;
  PermissionStatus _cameraStatus = PermissionStatus.denied;
  PermissionStatus _photosStatus = PermissionStatus.denied;
  bool _usesSystemPhotoPicker = false;

  @override
  void initState() {
    super.initState();
    _loadStorageStats();
    _loadPermissionStats();
  }

  Future<void> _loadPermissionStats() async {
    final snapshot = await ref.read(permissionServiceProvider).checkStatus();
    if (mounted) {
      setState(() {
        _cameraStatus = snapshot.cameraStatus;
        _photosStatus = snapshot.photosStatus;
        _usesSystemPhotoPicker = snapshot.usesSystemPhotoPicker;
      });
    }
  }

  String _permissionLabel(PermissionStatus status) {
    if (status.isGranted) return 'Allowed';
    if (status.isLimited) return 'Limited';
    if (status.isPermanentlyDenied) return 'Blocked';
    return 'Not allowed';
  }

  StatusBadgeTone _permissionTone(PermissionStatus status) {
    if (status.isGranted || status.isLimited) return StatusBadgeTone.success;
    if (status.isPermanentlyDenied) return StatusBadgeTone.danger;
    return StatusBadgeTone.warning;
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
    final storage = ref.watch(localStorageServiceProvider);
    final docs = ref.watch(documentsListProvider);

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
                            'Local device workspace',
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
                      showSelectedIcon: false,
                      style: ButtonStyle(
                        visualDensity: VisualDensity.compact,
                        padding: const WidgetStatePropertyAll(
                          EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                        ),
                        textStyle: WidgetStatePropertyAll(
                          textTheme.labelMedium?.copyWith(fontSize: 12.5),
                        ),
                      ),
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.light,
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Light', maxLines: 1, softWrap: false),
                          ),
                          icon: Icon(Icons.light_mode_outlined, size: 16),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Dark', maxLines: 1, softWrap: false),
                          ),
                          icon: Icon(Icons.dark_mode_outlined, size: 16),
                        ),
                        ButtonSegment(
                          value: ThemeMode.system,
                          label: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('System', maxLines: 1, softWrap: false),
                          ),
                          icon: Icon(Icons.brightness_auto_outlined, size: 16),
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
                      label: 'Local Database',
                      value: storage.isInitialized ? 'Ready' : 'Not initialized',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader(title: 'Permissions'),
              const SizedBox(height: AppSpacing.sm),
              CoverCueCard(
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Camera', style: textTheme.titleSmall),
                              Text(
                                'Scan paper policy documents',
                                style: textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        StatusBadge(
                          label: _permissionLabel(_cameraStatus),
                          tone: _permissionTone(_cameraStatus),
                        ),
                      ],
                    ),
                    const Divider(height: AppSpacing.lg),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Photos & Files',
                                style: textTheme.titleSmall,
                              ),
                              Text(
                                _usesSystemPhotoPicker
                                    ? 'Selected privately per import'
                                    : 'Import saved policy images',
                                style: textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        StatusBadge(
                          label: _usesSystemPhotoPicker
                              ? 'System Picker'
                              : _permissionLabel(_photosStatus),
                          tone: _usesSystemPhotoPicker
                              ? StatusBadgeTone.info
                              : _permissionTone(_photosStatus),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),
                    CoverCueButton(
                      label: 'Manage Permissions',
                      icon: Icons.security_rounded,
                      variant: CoverCueButtonVariant.secondary,
                      onPressed: () async {
                        final service = ref.read(permissionServiceProvider);
                        final result =
                            await service.requestScannerPermissions();
                        if (!result.cameraGranted &&
                            result.cameraPermanentlyDenied) {
                          await service.openSettings();
                        }
                        await _loadPermissionStats();
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader(title: 'Demo & Setup'),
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
