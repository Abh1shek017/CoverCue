import 'dart:io';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Describes whether Firebase has been configured for this build.
enum FirebaseBackendMode {
  localDemoMode,
  configured,
}

/// Safe Firebase initialization boundary.
///
/// On Android, `Firebase.initializeApp()` reads `android/app/google-services.json`
/// through the Google Services Gradle plugin — zero API keys in Dart source.
/// On platforms without native Firebase config, this gracefully activates
/// [FirebaseBackendMode.localDemoMode] without crashing or faking cloud sync.
class FirebaseBootstrap {
  FirebaseBackendMode _mode = FirebaseBackendMode.localDemoMode;
  String? _statusMessage;
  String? _projectId;
  String? _userId;
  bool _appCheckActivated = false;
  String? _appCheckError;
  String? _authError;

  FirebaseBackendMode get mode => _mode;
  bool get isConfigured => _mode == FirebaseBackendMode.configured;
  bool get isAppCheckActivated => _appCheckActivated;
  bool get isSignedIn => _userId != null && _userId!.isNotEmpty;
  String? get projectId => _projectId;
  String? get currentUserId => _userId;
  String? get appCheckError => _appCheckError;
  String? get authError => _authError;

  String get statusLabel => switch (_mode) {
        FirebaseBackendMode.localDemoMode => 'Local Demo Mode',
        FirebaseBackendMode.configured => 'Firebase Connected',
      };

  String get statusDetail =>
      _statusMessage ??
      'Firebase project not linked yet. Local storage and offline architecture are active.';

  Future<void> initialize() async {
    if (kIsWeb || !Platform.isAndroid) {
      _mode = FirebaseBackendMode.localDemoMode;
      _statusMessage =
          'Firebase native config is linked for Android. Add iOS/Web options via flutterfire configure when needed.';
      return;
    }

    try {
      FirebaseApp app;
      try {
        app = Firebase.apps.isEmpty
            ? await Firebase.initializeApp()
            : Firebase.app();
      } on FirebaseException catch (e) {
        if (e.code == 'duplicate-app') {
          app = Firebase.app();
        } else {
          rethrow;
        }
      }

      _projectId = app.options.projectId;
      _mode = FirebaseBackendMode.configured;

      try {
        await FirebaseAppCheck.instance.activate(
          providerAndroid: kDebugMode
              ? const AndroidDebugProvider()
              : const AndroidPlayIntegrityProvider(),
        );
        _appCheckActivated = true;
        _appCheckError = null;
      } catch (e) {
        _appCheckError = e.toString();
        if (kDebugMode) {
          debugPrint('CoverCue: App Check activation skipped/failed: $e');
        }
      }

      try {
        final auth = FirebaseAuth.instance;
        final existing = auth.currentUser;
        if (existing != null) {
          _userId = existing.uid;
        } else {
          final cred = await auth.signInAnonymously();
          _userId = cred.user?.uid;
        }
        _authError = null;
      } catch (e) {
        _authError = e.toString();
        // Offline launch or Anonymous Auth not yet enabled in Console — never crash.
        if (kDebugMode) {
          debugPrint('CoverCue: Anonymous sign-in skipped/failed: $e');
        }
      }

      _statusMessage = isSignedIn
          ? 'Connected to $_projectId (anonymous session active).'
          : 'Connected to $_projectId (Auth: ${_authError ?? "not signed in"}).';

      if (kDebugMode) {
        debugPrint(
          'CoverCue: Firebase initialized ($_projectId, appCheck=$_appCheckActivated, uid=${_userId ?? "none"}).',
        );
      }
    } catch (e) {
      _mode = FirebaseBackendMode.localDemoMode;
      _statusMessage = 'Firebase init failed: $e';
      if (kDebugMode) {
        debugPrint('CoverCue: Firebase init failed, using Local Demo Mode: $e');
      }
    }
  }
}
