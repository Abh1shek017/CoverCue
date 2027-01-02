import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/router/app_routes.dart';
import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/providers/core_providers.dart';
import '../../../core/widgets/covercue_backdrop.dart';
import '../../../core/widgets/covercue_button.dart';
import '../../../core/widgets/covercue_card.dart';
import '../../../core/widgets/section_header.dart';
import '../../../core/widgets/status_badge.dart';
import '../../../shared/models/enums.dart';
import '../application/document_processing_controller.dart';

/// Screen 3: Document Scanner launcher & capture review.
class ScannerScreen extends ConsumerStatefulWidget {
  const ScannerScreen({super.key});

  @override
  ConsumerState<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends ConsumerState<ScannerScreen> {
  final _titleController = TextEditingController();
  DocumentType _selectedType = DocumentType.health;
  List<String> _scannedPaths = const [];
  bool _isScanning = false;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _showCameraPermissionDialog({
    required bool permanentlyDenied,
  }) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Camera permission needed'),
        content: Text(
          permanentlyDenied
              ? 'Camera access is turned off for CoverCue. Enable Camera in App Settings to scan policy pages.'
              : 'CoverCue uses your camera to capture paper policy documents offline.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          if (permanentlyDenied)
            TextButton(
              onPressed: () async {
                Navigator.of(ctx).pop();
                await ref.read(permissionServiceProvider).openSettings();
              },
              child: const Text('Open Settings'),
            )
          else
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                _launchScanner();
              },
              child: const Text('Allow'),
            ),
        ],
      ),
    );
  }

  Future<void> _launchScanner() async {
    setState(() {
      _isScanning = true;
      _errorMessage = null;
    });

    try {
      final perms = await ref
          .read(permissionServiceProvider)
          .requestScannerPermissions();
      if (!mounted) return;
      if (!perms.cameraGranted) {
        setState(() => _isScanning = false);
        await _showCameraPermissionDialog(
          permanentlyDenied: perms.cameraPermanentlyDenied,
        );
        return;
      }

      final images = await ref.read(scannerDataSourceProvider).scanDocument();
      if (!mounted) return;
      if (images.isNotEmpty) {
        setState(() => _scannedPaths = [..._scannedPaths, ...images]);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
            e.toString().replaceFirst(RegExp(r'^[A-Za-z]+:\s*'), '');
      });
    } finally {
      if (mounted) setState(() => _isScanning = false);
    }
  }

  Future<void> _saveAndProcess() async {
    if (_scannedPaths.isEmpty || _isSaving) return;
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final docId = await ref
          .read(documentProcessingControllerProvider.notifier)
          .createCapturedDocument(
            rawImagePaths: _scannedPaths,
            title: _titleController.text,
            documentType: _selectedType,
          );
      if (!mounted) return;
      context.pushReplacement(AppRoutes.processingPath(docId));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage =
            e.toString().replaceFirst(RegExp(r'^[A-Za-z]+:\s*'), '');
      });
    }
  }

  void _removePage(int index) {
    final next = List<String>.from(_scannedPaths)..removeAt(index);
    setState(() => _scannedPaths = next);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Scan Document')),
      body: CoverCueBackdrop(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.pagePadding),
            children: [
              CoverCueCard(
                variant: CoverCueCardVariant.heroSlab,
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.document_scanner_outlined,
                          color: const Color(0xFFF6E6B8),
                          size: 28,
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            _scannedPaths.isEmpty
                                ? 'Capture policy pages'
                                : '${_scannedPaths.length} page${_scannedPaths.length == 1 ? '' : 's'} ready',
                            style: textTheme.headlineSmall?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      'Google ML Kit detects edges, crops shadows, supports multi-page scans, and imports from gallery. OCR runs completely offline.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.84),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    FilledButton.icon(
                      onPressed: _isScanning ? null : _launchScanner,
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF1E1A18),
                      ),
                      icon: _isScanning
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFF1E1A18),
                              ),
                            )
                          : Icon(
                              _scannedPaths.isEmpty
                                  ? Icons.camera_alt_outlined
                                  : Icons.add_a_photo_outlined,
                            ),
                      label: Text(
                        _isScanning
                            ? 'Opening scanner...'
                            : (_scannedPaths.isEmpty
                                ? 'Open Camera Scanner'
                                : 'Add More Pages'),
                      ),
                    ),
                  ],
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: AppSpacing.lg),
                CoverCueCard(
                  borderColor: colors.danger.withValues(alpha: 0.4),
                  backgroundColor: colors.danger.withValues(alpha: 0.08),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: colors.danger,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              const SectionHeader(title: 'Document Details'),
              const SizedBox(height: AppSpacing.sm),
              CoverCueCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _titleController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Document Title (optional)',
                        hintText: 'e.g. Sharma Family Health Policy',
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text('Category', style: textTheme.labelMedium),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: DocumentType.values.map((type) {
                        final selected = type == _selectedType;
                        return ChoiceChip(
                          label: Text(type.label),
                          selected: selected,
                          onSelected: (_) =>
                              setState(() => _selectedType = type),
                          selectedColor: colors.highlight,
                          checkmarkColor: colors.textPrimary,
                          side: BorderSide(
                            color: selected
                                ? colors.secondary.withValues(alpha: 0.7)
                                : colors.border,
                          ),
                          labelStyle: textTheme.labelMedium?.copyWith(
                            color: colors.textPrimary,
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              if (_scannedPaths.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xl),
                SectionHeader(
                  title: 'Captured Pages (${_scannedPaths.length})',
                  actionLabel: 'Clear all',
                  onAction: () => setState(() => _scannedPaths = const []),
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  height: 156,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _scannedPaths.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(width: AppSpacing.md),
                    itemBuilder: (context, index) {
                      final raw = _scannedPaths[index];
                      final path = raw.startsWith('file://')
                          ? Uri.parse(raw).toFilePath()
                          : raw;
                      return SizedBox(
                        width: 112,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(14),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: colors.surfaceMuted,
                                    border: Border.all(color: colors.border),
                                  ),
                                  child: Image.file(
                                    File(path),
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Center(
                                      child: Icon(
                                        Icons.image_not_supported_outlined,
                                        color: colors.textMuted,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: 6,
                              bottom: 6,
                              child: StatusBadge(
                                label: 'P${index + 1}',
                                tone: StatusBadgeTone.neutral,
                              ),
                            ),
                            Positioned(
                              right: 4,
                              top: 4,
                              child: IconButton.filled(
                                iconSize: 16,
                                padding: const EdgeInsets.all(4),
                                constraints: const BoxConstraints(
                                  minWidth: 26,
                                  minHeight: 26,
                                ),
                                style: IconButton.styleFrom(
                                  backgroundColor:
                                      Colors.black.withValues(alpha: 0.65),
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: () => _removePage(index),
                                icon: const Icon(Icons.close_rounded),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                CoverCueButton(
                  label: 'Save & Extract Text',
                  icon: Icons.auto_awesome_outlined,
                  isLoading: _isSaving,
                  onPressed: _saveAndProcess,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
