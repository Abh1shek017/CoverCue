import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

class ScannerPermissionResult {
  const ScannerPermissionResult({
    required this.cameraGranted,
    required this.cameraPermanentlyDenied,
  });

  final bool cameraGranted;
  final bool cameraPermanentlyDenied;
}

class PermissionSnapshot {
  const PermissionSnapshot({
    required this.cameraStatus,
    required this.photosStatus,
    required this.usesSystemPhotoPicker,
  });

  final PermissionStatus cameraStatus;
  final PermissionStatus photosStatus;
  final bool usesSystemPhotoPicker;
}

/// Manages only the permissions CoverCue genuinely requires:
/// - **Camera:** scanning paper policy documents.
/// - **Photos (iOS / legacy Android ≤12):** Android 13+ uses the private System
///   Photo Picker via Google Play Services, so `READ_MEDIA_IMAGES` is not requested.
///
/// App-private storage (`covercue_media/`) requires zero storage permission.
class PermissionService {
  bool get _isMobile => !kIsWeb && (Platform.isAndroid || Platform.isIOS);
  bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  Future<PermissionSnapshot> checkStatus() async {
    if (!_isMobile) {
      return const PermissionSnapshot(
        cameraStatus: PermissionStatus.granted,
        photosStatus: PermissionStatus.granted,
        usesSystemPhotoPicker: false,
      );
    }

    final camera = await Permission.camera.status;
    if (_isAndroid) {
      return PermissionSnapshot(
        cameraStatus: camera,
        photosStatus: PermissionStatus.granted,
        usesSystemPhotoPicker: true,
      );
    }

    final photos = await Permission.photos.status;
    return PermissionSnapshot(
      cameraStatus: camera,
      photosStatus: photos,
      usesSystemPhotoPicker: false,
    );
  }

  /// Requests Camera permission for document scanning. On Android, gallery
  /// import uses Play Services' private System Photo Picker (no permission needed).
  Future<ScannerPermissionResult> requestScannerPermissions() async {
    if (!_isMobile) {
      return const ScannerPermissionResult(
        cameraGranted: true,
        cameraPermanentlyDenied: false,
      );
    }

    var cameraStatus = await Permission.camera.status;
    if (!cameraStatus.isGranted) {
      cameraStatus = await Permission.camera.request();
    }

    if (Platform.isIOS) {
      final photosStatus = await Permission.photos.status;
      if (!photosStatus.isGranted && !photosStatus.isPermanentlyDenied) {
        await Permission.photos.request();
      }
    }

    return ScannerPermissionResult(
      cameraGranted: cameraStatus.isGranted || cameraStatus.isLimited,
      cameraPermanentlyDenied: cameraStatus.isPermanentlyDenied,
    );
  }

  Future<bool> openSettings() => openAppSettings();
}
